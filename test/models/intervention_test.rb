require "test_helper"

class InterventionTest < ActiveSupport::TestCase
  setup { travel_to Date.new(2026, 12, 12) }

  def free_intervention(**attributes)
    boats(:alize).interventions.new({ equipment: equipment(:rigging), title: "Changement des ridoirs", performed_on: Date.new(2026, 12, 1) }.merge(attributes))
  end

  test "a free intervention needs an equipment of the boat, a title and a date" do
    assert free_intervention.valid?

    intervention = boats(:alize).interventions.new
    assert_not intervention.valid?
    assert intervention.errors.of_kind?(:equipment, :blank)
    assert intervention.errors.of_kind?(:title, :blank)
    assert intervention.errors.of_kind?(:performed_on, :blank)

    intervention = free_intervention(equipment: equipment(:mistral_engine))
    assert intervention.tap(&:validate).errors.of_kind?(:equipment, :invalid)
  end

  test "the date cannot be in the future, in the owner's time zone" do
    assert free_intervention(performed_on: Date.new(2026, 12, 12)).valid?
    assert free_intervention(performed_on: Date.new(2026, 12, 13)).tap(&:validate).errors.of_kind?(:performed_on, :in_future)
  end

  test "the provider is kept only for a professional" do
    intervention = free_intervention(performed_by: :owner, provider_name: "  Chantier   du port ")
    intervention.validate
    assert_nil intervention.provider_name

    intervention = free_intervention(performed_by: :professional, provider_name: "  Chantier   du port ")
    intervention.validate
    assert_equal "Chantier du port", intervention.provider_name
  end

  test "labor cost is typed in euros and stored in cents" do
    assert_equal 12050, free_intervention(labor_cost: "120,50").labor_cost_cents
    assert_equal 12050, free_intervention(labor_cost: "120.5").labor_cost_cents
    assert_equal 125000, free_intervention(labor_cost: "1 250 €").labor_cost_cents
    assert_nil free_intervention(labor_cost: "").labor_cost_cents
    assert_equal "185,00", interventions(:impeller_replacement).labor_cost

    intervention = free_intervention(labor_cost: "beaucoup")
    assert_not intervention.valid?
    assert intervention.errors.of_kind?(:labor_cost, :not_an_amount)
    assert_equal "beaucoup", intervention.labor_cost
  end

  test "hours are kept only for an equipment with an hour meter" do
    intervention = free_intervention(hours: 1300)
    intervention.validate
    assert_nil intervention.hours

    intervention = free_intervention(equipment: equipment(:port_engine), hours: 1300)
    intervention.validate
    assert_equal 1300, intervention.hours
  end

  test "the hours become a reading of the meter" do
    intervention = free_intervention(equipment: equipment(:port_engine), hours: 1300, title: "Changement de la courroie")

    assert_difference -> { equipment(:port_engine).hour_meter_readings.count } do
      intervention.save!
    end
    assert_equal 1300, equipment(:port_engine).current_hours
    assert_equal Date.new(2026, 12, 1), equipment(:port_engine).latest_reading.read_on
  end

  test "the same reading is not taken twice" do
    intervention = free_intervention(equipment: equipment(:port_engine), hours: 1248, performed_on: Date.new(2026, 10, 15))

    assert_no_difference -> { HourMeterReading.count } do
      intervention.save!
    end
  end

  test "hours cannot go below an earlier reading nor above a later one" do
    intervention = free_intervention(equipment: equipment(:port_engine), hours: 1100)
    assert_not intervention.valid?
    assert intervention.errors.of_kind?(:hours, :below_previous)
    assert_includes intervention.errors.full_messages, "Heures relevées inférieures au relevé précédent (1\u00A0248\u00A0h le 15/10/2026) : saisissez une valeur plus élevée"

    intervention = free_intervention(equipment: equipment(:port_engine), hours: 1250, performed_on: Date.new(2026, 6, 1))
    assert intervention.tap(&:validate).errors.of_kind?(:hours, :above_next)
  end

  test "photos must be images, invoices images or PDF" do
    intervention = free_intervention
    intervention.photos.attach(fixture_file_upload("photo.jpg", "image/jpeg"))
    intervention.invoices.attach(fixture_file_upload("invoice.pdf", "application/pdf"))
    assert intervention.valid?

    intervention = free_intervention
    intervention.photos.attach(fixture_file_upload("invoice.pdf", "application/pdf"))
    intervention.invoices.attach(fixture_file_upload("notes.txt", "text/plain"))
    assert_not intervention.valid?
    assert intervention.errors.of_kind?(:photos, :content_type)
    assert intervention.errors.of_kind?(:invoices, :content_type)
    assert_includes intervention.errors.full_messages.join, "notes.txt : format non accepté"
  end

  test "files are limited in number and size" do
    intervention = free_intervention
    intervention.photos.attach(Array.new(Intervention::MAX_FILES + 1) { fixture_file_upload("photo.jpg", "image/jpeg") })
    assert intervention.tap(&:validate).errors.of_kind?(:photos, :too_many)

    intervention = free_intervention
    intervention.invoices.attach(io: StringIO.new("%PDF-1.4"), filename: "big.pdf", content_type: "application/pdf")
    intervention.invoices.first.blob.byte_size = AttachmentRules::MAX_SIZE + 1
    assert intervention.tap(&:validate).errors.of_kind?(:invoices, :too_big)
  end

  test "labor is kept only for a professional" do
    intervention = free_intervention(performed_by: :owner, labor_cost: "120")
    assert intervention.valid?
    assert_nil intervention.labor_cost_cents

    intervention = free_intervention(performed_by: :professional, labor_cost: "120")
    assert intervention.valid?
    assert_equal 12000, intervention.labor_cost_cents
  end

  test "labor saved on the owner's own work before is not counted" do
    owner_work = interventions(:oil_change_last_year)
    owner_work.update_column(:labor_cost_cents, 9000)

    assert_nil owner_work.billed_labor_cents
    assert_nil owner_work.cost_cents
    assert_equal({ labor: 0, equipment: 0 }, Intervention.costs_by_year(boats(:alize).interventions)[2025])
    assert_equal 18500, interventions(:impeller_replacement).billed_labor_cents
  end

  test "labor and equipment bought by year, most recent first" do
    interventions(:rigging_inspection).update!(equipment_price_cents: 120000)
    totals = Intervention.costs_by_year(boats(:alize).interventions)

    assert_equal({ 2026 => { labor: 18500 + 32050, equipment: 120000 }, 2025 => { labor: 0, equipment: 0 } }, totals)
    assert_equal [ 2026, 2025 ], totals.keys
  end

  test "the cost of an intervention adds labor and the equipment bought" do
    assert_nil free_intervention.cost_cents
    assert_equal 8000, free_intervention(equipment_price: "80").cost_cents
    assert_equal 13000, free_intervention(performed_by: :professional, labor_cost: "50", equipment_price: "80").cost_cents
    assert free_intervention(equipment_price: "cher").tap(&:validate).errors.of_kind?(:equipment_price, :not_an_amount)
  end

  test "the journal of a boat is newest first" do
    assert_equal %w[ impeller_replacement rigging_inspection oil_change_last_year ].map { interventions(it) }, boats(:alize).interventions.to_a
  end

  test "an equipment's history includes what is stored under it" do
    engine = equipment(:port_engine)

    assert_equal [ engine.id, equipment(:impeller).id ].sort, engine.subtree_ids.sort
    assert_includes Intervention.where(equipment_id: engine.subtree_ids), interventions(:impeller_replacement)
  end

  test "destroying the equipment destroys its history" do
    assert_difference -> { Intervention.count }, -2 do
      equipment(:port_engine).destroy!
    end
  end

  test "destroying a task keeps the intervention" do
    maintenance_plans(:oil_change).destroy!

    assert_nil interventions(:oil_change_last_year).reload.maintenance_task
  end

  test "the reading follows the corrected hours, date and equipment, and goes with them" do
    intervention = free_intervention(equipment: equipment(:port_engine), hours: 1300, title: "Changement de la courroie")
    intervention.save!
    reading = intervention.hour_meter_reading

    intervention.update!(hours: 1310, performed_on: Date.new(2026, 12, 2))
    assert_equal [ 1310, Date.new(2026, 12, 2) ], [ reading.reload.hours, reading.read_on ]

    intervention.update!(equipment: equipment(:starboard_engine))
    assert_equal equipment(:starboard_engine), reading.reload.equipment

    assert_difference -> { HourMeterReading.count }, -1 do
      intervention.update!(equipment: equipment(:rigging)) # no hour meter: the hours go
    end
    assert_nil intervention.hours
  end

  test "a corrected reading still follows the meter's sequence" do
    intervention = free_intervention(equipment: equipment(:port_engine), hours: 1300)
    intervention.save!

    assert_not intervention.update(hours: 1240)
    assert intervention.errors.of_kind?(:hours, :below_previous)
  end

  test "the reading taken apart that day becomes the intervention's, and goes with it" do
    intervention = free_intervention(equipment: equipment(:port_engine), hours: 1248, performed_on: Date.new(2026, 10, 15))
    intervention.save!
    assert_equal hour_meter_readings(:port_autumn), intervention.hour_meter_reading

    assert_difference -> { HourMeterReading.count }, -1 do
      intervention.destroy!
    end
  end

  test "correcting an intervention reschedules the next task counted from it, not an older one" do
    completion = MaintenanceTask::Completion.new(maintenance_tasks(:oil_change), performed_on: Date.new(2026, 12, 5), hours: 1251)
    completion.call
    intervention = completion.intervention

    intervention.update!(performed_on: Date.new(2026, 12, 1), hours: 1250)
    assert_equal [ Date.new(2027, 12, 1), 1450 ], [ completion.next_task.reload.due_on, completion.next_task.due_hours ]
    assert_equal completion.next_task, intervention.rescheduled_task

    older = interventions(:oil_change_last_year)
    older.update!(performed_on: Date.new(2025, 11, 21))
    assert_nil older.rescheduled_task
    assert_equal Date.new(2027, 12, 1), completion.next_task.reload.due_on
  end

  test "the plan's parts are proposed as used, what was entered wins" do
    task = maintenance_tasks(:oil_change)
    intervention = boats(:alize).interventions.new(maintenance_task: task)

    proposed = intervention.planned_consumptions(task)
    assert_equal [ [ parts(:oil_filter), 1 ], [ parts(:oil), BigDecimal("5.5") ] ], proposed.map { |movement| [ movement.part, movement.used_quantity ] }.sort_by { |part, _| part.name }
    assert intervention.stock_movements.empty?, "only proposed, not built"

    intervention.stock_movements.build(part: parts(:oil), used_quantity: 4)
    assert_equal [ 1, 4 ], intervention.planned_consumptions(task).sort_by { |movement| movement.part.name }.map(&:used_quantity)
    assert_empty intervention.planned_consumptions(maintenance_tasks(:rigging_check))
  end

  test "a free intervention can use parts, and gives them back when deleted" do
    intervention = boats(:alize).interventions.create!(equipment: equipment(:impeller), title: "Turbine", performed_on: Date.new(2026, 12, 1),
      stock_movements_attributes: [ { part_id: parts(:impeller).id, used_quantity: "1" }, { part_id: "", used_quantity: "" } ])

    assert_equal 1, intervention.stock_movements.size
    assert_equal 0, parts(:impeller).reload.quantity_on_hand

    intervention.destroy!
    assert_equal 1, parts(:impeller).reload.quantity_on_hand
  end

  test "destroying the equipment keeps the parts it used out of the stock" do
    assert_no_difference [ -> { parts(:oil).reload.quantity_on_hand }, -> { parts(:oil_filter).reload.quantity_on_hand } ] do
      assert_no_difference -> { StockMovement.count } do
        equipment(:port_engine).destroy!
      end
    end

    oil_used = stock_movements(:oil_used).reload
    assert oil_used.adjustment?
    assert_nil oil_used.intervention_id
    assert_equal BigDecimal("-5.5"), oil_used.quantity
    assert_equal parts(:oil).stock_movements.sum(:quantity), parts(:oil).reload.quantity_on_hand
  end

  test "destroying the boat keeps the parts its journal used out of the common stock" do
    assert_no_difference -> { parts(:oil).reload.quantity_on_hand } do
      boats(:alize).destroy!
    end
    assert parts(:oil).destroy, "no intervention uses the part any more"
  end

  test "correcting the parts used corrects the stock" do
    intervention = interventions(:oil_change_last_year)
    oil_used = stock_movements(:oil_used)

    intervention.update!(stock_movements_attributes: [ { id: oil_used.id, used_quantity: "5" }, { id: stock_movements(:oil_filter_used).id, used_quantity: "" } ])

    assert_equal BigDecimal("3.5"), parts(:oil).reload.quantity_on_hand
    assert_equal 3, parts(:oil_filter).reload.quantity_on_hand
    assert_not StockMovement.exists?(stock_movements(:oil_filter_used).id)
  end

  test "the parts used follow the date of the intervention" do
    interventions(:oil_change_last_year).update!(performed_on: Date.new(2025, 11, 22))

    assert_equal Date.new(2025, 11, 22), stock_movements(:oil_used).reload.occurred_on
  end

  test "a part only once per intervention" do
    intervention = boats(:alize).interventions.new(equipment: equipment(:impeller), title: "Turbine", performed_on: Date.new(2026, 12, 1),
      stock_movements_attributes: [ { part_id: parts(:impeller).id, used_quantity: "1" }, { part_id: parts(:impeller).id, used_quantity: "1" } ])

    assert_not intervention.valid?
    assert intervention.errors.of_kind?(:stock_movements, :duplicate_part)
  end

  test "parts cost at the current unit price" do
    assert_equal 1890 + 5225, interventions(:oil_change_last_year).parts_cost_cents
    assert_nil interventions(:rigging_inspection).parts_cost_cents
  end
end
