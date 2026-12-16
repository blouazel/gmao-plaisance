require "test_helper"

class Equipment::ReplacementTest < ActiveSupport::TestCase
  setup do
    travel_to Date.new(2026, 12, 12)
    @boat = boats(:alize)
    @winch = @boat.equipment.create!(name: "Winch bâbord", category: :running_rigging, brand: "Lewmar", model_ref: "40 ST",
      serial_number: "L-1234", installed_on: Date.new(2018, 5, 3), warranty_until: Date.new(2020, 5, 3))
    @service = @winch.maintenance_plans.create!(title: "Révision du winch", interval_months: 12, last_done_on: Date.new(2026, 4, 1))
    @old_service = @boat.interventions.create!(equipment: @winch, title: "Graissage", performed_on: Date.new(2026, 4, 1))
  end

  def replace(equipment = @winch, **attributes)
    Equipment::Replacement.new(equipment, { replaced_on: Date.new(2026, 12, 1), brand: "Harken", model_ref: "46.2 STA" }.merge(attributes))
  end

  test "replacing a winch keeps the old one in the log and fits the new one" do
    replacement = replace(serial_number: "H-99", warranty_until: Date.new(2029, 12, 1), performed_by: "professional",
      provider_name: "Accastillage du port", labor_cost: "80", equipment_price: "1 249,90")

    assert_difference -> { @boat.interventions.count } do
      assert replacement.save, replacement.errors.full_messages.to_sentence
    end

    intervention = replacement.intervention
    assert_equal "Remplacement : Lewmar 40 ST → Harken 46.2 STA", intervention.title
    assert_equal [ Date.new(2026, 12, 1), 8000, 124990, "Accastillage du port" ],
      [ intervention.performed_on, intervention.labor_cost_cents, intervention.equipment_price_cents, intervention.provider_name ]
    assert intervention.replacement?

    record = replacement.record
    assert_equal [ "Lewmar", "40 ST", "L-1234", Date.new(2018, 5, 3) ],
      [ record.previous_brand, record.previous_model_ref, record.previous_serial_number, record.previous_installed_on ]
    assert_equal "Harken 46.2 STA", record.make_and_model
    assert_not record.meter_reset?

    @winch.reload
    assert_equal [ "Harken", "46.2 STA", "H-99", Date.new(2026, 12, 1), Date.new(2029, 12, 1) ],
      [ @winch.brand, @winch.model_ref, @winch.serial_number, @winch.installed_on, @winch.warranty_until ]
    assert_equal record, @winch.replacements.first
    assert_includes @winch.interventions, @old_service, "the history stays on the equipment"
  end

  test "the plans kept start again from the replacement" do
    assert_equal Date.new(2027, 4, 1), @service.open_task.due_on

    assert replace.save

    task = @service.reload.open_task
    assert_equal [ Date.new(2026, 12, 1), Date.new(2027, 12, 1) ], [ task.baseline_on, task.due_on ]
  end

  test "the plans left are deactivated, and the parts only they used are listed" do
    engine = equipment(:port_engine)
    replacement = replace(engine, brand: "Volvo Penta", model_ref: "D1-30", hours: 1250,
      kept_plan_ids: [ maintenance_plans(:wintering).id.to_s, "" ])

    assert replacement.save, replacement.errors.full_messages.to_sentence

    assert_not maintenance_plans(:oil_change).reload.active?
    assert maintenance_tasks(:oil_change).reload.cancelled?
    assert maintenance_plans(:wintering).reload.active?
    assert_equal [ parts(:oil), parts(:oil_filter) ].sort_by(&:name), replacement.orphaned_parts.sort_by(&:name)
  end

  test "a part still planned elsewhere is not listed" do
    maintenance_plans(:rigging_check).plan_parts.create!(part: parts(:oil), quantity: 1)
    replacement = replace(equipment(:port_engine), hours: 1250, kept_plan_ids: [ "" ])

    assert replacement.save
    assert_equal [ parts(:oil_filter) ], replacement.orphaned_parts
  end

  test "an engine with a new meter starts a new sequence of readings" do
    engine = equipment(:port_engine)
    replacement = replace(engine, brand: "Volvo Penta", model_ref: "D1-30", hours: 0)

    assert replacement.meter_reset?
    assert replacement.save, replacement.errors.full_messages.to_sentence

    record = replacement.record
    assert_equal 1248, record.previous_hours
    assert_equal [ hour_meter_readings(:port_spring), hour_meter_readings(:port_autumn) ], record.retired_readings.to_a
    assert_equal 0, engine.reload.current_hours
    assert_equal [ 0 ], engine.hour_meter_readings.map(&:hours)

    task = maintenance_plans(:oil_change).open_task
    assert_equal [ Date.new(2026, 12, 1), 0, 200 ], [ task.baseline_on, task.baseline_hours, task.due_hours ]

    reading = engine.hour_meter_readings.new(read_on: Date.new(2026, 12, 10), hours: 12)
    assert reading.valid?, "the new meter only follows its own readings"
    assert interventions(:oil_change_last_year).update(hours: 1010), "an old intervention still follows the old meter"
  end

  test "an engine keeping its meter goes on with the same sequence" do
    engine = equipment(:port_engine)
    replacement = replace(engine, hours: 1260)

    assert_not replacement.meter_reset?
    assert replacement.save
    assert_nil replacement.record.previous_hours
    assert_equal [ 1260, 1248, 1200 ], engine.reload.hour_meter_readings.map(&:hours)
  end

  test "an engine needs its meter's hours" do
    replacement = replace(equipment(:port_engine))

    assert_not replacement.save
    assert replacement.errors.of_kind?(:hours, :blank)
  end

  test "the price of the equipment must be an amount" do
    replacement = replace(equipment_price: "beaucoup")

    assert_not replacement.save
    assert replacement.errors.of_kind?(:equipment_price, :not_an_amount)
    assert_equal "beaucoup", replacement.equipment_price
  end

  test "the new unit needs a make, a model or a serial number" do
    replacement = replace(brand: " ", model_ref: nil)
    assert_not replacement.save
    assert replacement.errors.of_kind?(:model_ref, :blank)

    assert replace(brand: nil, model_ref: nil, serial_number: "H-99").valid?
  end

  test "the replacement cannot precede the installation, nor be in the future" do
    replacement = replace(replaced_on: Date.new(2018, 1, 1))
    assert_not replacement.valid?
    assert replacement.errors.of_kind?(:replaced_on, :before_installation)

    replacement = replace(replaced_on: Date.new(2026, 12, 13))
    assert_not replacement.valid?
    assert replacement.errors.of_kind?(:replaced_on, :in_future)
  end

  test "nothing changes when the replacement fails" do
    engine = equipment(:port_engine)
    @boat.interventions.create!(equipment: engine, title: "Contrôle", performed_on: Date.new(2026, 12, 5), hours: 1300)

    assert_no_difference -> { Intervention.count } do
      assert_not replace(engine, hours: 1310).save, "the meter read 1 300 h after the replacement"
    end
    assert_equal "3YM30", engine.reload.model_ref
  end

  test "the manufacturer plans of a new model of the catalog are copied from the replacement" do
    engine = equipment(:starboard_engine)
    replacement = replace(engine, brand: "Yanmar", model_ref: "3YM30", hours: 0, apply_catalog_plan: "1")

    assert replacement.save, replacement.errors.full_messages.to_sentence

    assert_equal catalog_products(:yanmar_3ym30), engine.reload.catalog_product
    plans = engine.maintenance_plans.where.not(catalog_maintenance_plan_id: nil)
    assert_equal 3, plans.size
    assert plans.all? { |plan| plan.open_task.baseline_on == Date.new(2026, 12, 1) }
  end

  test "another model drops the link to the catalog" do
    engine = equipment(:starboard_engine)
    Equipment::CatalogFitting.new(engine, product_id: catalog_products(:yanmar_3ym30).id).save!

    assert replace(engine, brand: "Volvo Penta", model_ref: "Inconnu", hours: 0).save
    assert_nil engine.reload.catalog_product
    assert_equal catalog_products(:yanmar_3ym30), engine.replacements.first.previous_catalog_product
  end

  test "a replacement stays in the log until its equipment goes" do
    replacement = replace(equipment(:port_engine), hours: 0)
    replacement.save!
    intervention = replacement.intervention

    assert_not intervention.destroy
    assert intervention.errors.of_kind?(:base, :replacement_kept)
    assert_not intervention.update(equipment: equipment(:starboard_engine))

    assert_difference -> { HourMeterReading.count }, -3 do
      equipment(:port_engine).destroy!
    end
    assert_not EquipmentReplacement.exists?(replacement.record.id)
  end

  test "correcting the date of the replacement moves the installation" do
    replacement = replace
    replacement.save!

    replacement.intervention.update!(performed_on: Date.new(2026, 11, 28))
    assert_equal Date.new(2026, 11, 28), @winch.reload.installed_on
  end
end
