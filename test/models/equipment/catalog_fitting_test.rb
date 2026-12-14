require "test_helper"

class Equipment::CatalogFittingTest < ActiveSupport::TestCase
  setup do
    travel_to Date.new(2026, 12, 13)
    @boat = boats(:alize)
    @user = users(:one)
  end

  def fit(equipment, engine_model = catalog_products(:yanmar_3ym30))
    Equipment::CatalogFitting.new(equipment, product_id: engine_model&.id).tap { |fitting| assert fitting.save }
  end

  def new_engine(**attributes)
    @boat.equipment.new(parent: equipment(:propulsion), name: "Moteur", **attributes)
  end

  test "without an engine model, saves the equipment alone" do
    engine = new_engine(name: "Guindeau")

    assert_no_difference -> { MaintenancePlan.count } do
      fit(engine, nil)
    end
    assert engine.persisted?
    assert_nil engine.catalog_product
    assert_not engine.tracks_hours?
  end

  test "fills the make and the model, and names an unnamed engine" do
    engine = fit(new_engine(name: "", brand: "Ianmar")).equipment

    assert_equal "Moteur", engine.name
    assert_equal [ "Yanmar", "3YM30" ], [ engine.brand, engine.model_ref ]
    assert_equal catalog_products(:yanmar_3ym30), engine.catalog_product
  end

  test "copies the manufacturer plans with their catalog link and opens their tasks" do
    engine = fit(new_engine(installed_on: Date.new(2026, 5, 1), tracks_hours: true)).equipment

    plans = engine.maintenance_plans.reorder(:id).to_a
    assert_equal [ "Vidange huile moteur", "Remplacement du filtre à huile", "Hivernage du moteur" ], plans.map(&:title)
    assert_equal catalog_maintenance_plans(:ym_oil, :ym_oil_filter, :ym_wintering), plans.map(&:catalog_maintenance_plan)
    assert_equal [ 150, 12 ], [ plans.first.interval_hours, plans.first.interval_months ]
    assert_equal "Moteur chaud, aspirer l'huile par la jauge.", plans.first.instructions
    assert plans.last.wintering?

    oil_change = plans.first.open_task
    assert_equal Date.new(2026, 5, 1), oil_change.baseline_on
    assert_equal Date.new(2027, 5, 1), oil_change.due_on
    assert_equal 150, oil_change.due_hours
    assert_equal Date.new(2027, 10, 15), plans.last.open_task.due_on
  end

  test "without an hour meter, the plans keep their calendar or season, a plan in hours alone is left out" do
    catalog_products(:yanmar_3ym30).maintenance_plans.create!(key: "hours_only", title: "Contrôle des injecteurs", interval_hours: 1000)
    engine = fit(new_engine(installed_on: Date.new(2026, 5, 1))).equipment

    assert_not engine.tracks_hours?
    plans = engine.maintenance_plans.reorder(:id).to_a
    assert_equal [ "Vidange huile moteur", "Remplacement du filtre à huile", "Hivernage du moteur" ], plans.map(&:title)
    assert_equal [ [ nil, 12 ], [ nil, 12 ], [ nil, nil ] ], plans.map { [ it.interval_hours, it.interval_months ] }

    oil_change = plans.first.open_task
    assert_equal [ Date.new(2027, 5, 1), nil ], [ oil_change.due_on, oil_change.due_hours ]
    assert_equal :upcoming, oil_change.deadline.status
    travel_to Date.new(2027, 5, 2)
    assert_equal :overdue, oil_change.reload.deadline.status
  end

  test "an engine with readings counts its plans from today and its current hours" do
    engine = equipment(:port_engine)
    engine.maintenance_plans.destroy_all

    fit(engine)

    oil_change = engine.maintenance_plans.find_by!(catalog_maintenance_plan: catalog_maintenance_plans(:ym_oil)).open_task
    assert_equal [ Date.new(2026, 12, 13), 1248 ], [ oil_change.baseline_on, oil_change.baseline_hours ]
    assert_equal [ Date.new(2027, 12, 13), 1398 ], [ oil_change.due_on, oil_change.due_hours ]
  end

  test "reuses a part of the stock with the same reference and adds the others to the common stock" do
    engine = new_engine(tracks_hours: true)

    assert_difference -> { @user.parts.count }, 1 do
      fit(engine)
    end

    filter_plan = engine.maintenance_plans.find_by!(title: "Remplacement du filtre à huile")
    assert_equal [ parts(:oil_filter) ], filter_plan.plan_parts.map(&:part)
    assert_equal catalog_plan_parts(:ym_oil_filter), filter_plan.plan_parts.first.catalog_plan_part

    oil = engine.maintenance_plans.find_by!(title: "Vidange huile moteur").plan_parts.sole
    assert_equal [ "Huile moteur 15W-40 API CD", "liter", nil ], [ oil.part.name, oil.part.unit, oil.part.boat_id ]
    assert_equal 2.8, oil.quantity
  end

  test "two engines of the same model share their parts" do
    fit(new_engine(side: :port))

    assert_no_difference -> { @user.parts.count } do
      fit(new_engine(side: :starboard))
    end
  end

  test "reuses a part of the same name, whatever the case" do
    part = @user.parts.create!(name: "huile moteur 15w-40 api cd", unit: :liter)
    engine = fit(new_engine).equipment

    assert_includes engine.maintenance_plans.flat_map { it.plan_parts.map(&:part) }, part
  end

  test "a plan already copied is not copied twice" do
    engine = fit(new_engine).equipment

    assert_no_difference -> { engine.maintenance_plans.count } do
      fit(engine)
    end
  end

  test "an invalid engine copies nothing" do
    fitting = Equipment::CatalogFitting.new(new_engine(name: "x" * 101), product_id: catalog_products(:yanmar_3ym30).id)

    assert_no_difference -> { Equipment.count + MaintenancePlan.count + Part.count } do
      assert_not fitting.save
    end
    assert fitting.errors.of_kind?(:name, :too_long)
    assert_raises(ActiveRecord::RecordInvalid) { fitting.save! }
  end

  test "an unknown engine model is ignored" do
    fitting = Equipment::CatalogFitting.new(new_engine, product_id: -1)

    assert_nil fitting.product
    assert fitting.save
    assert_empty fitting.equipment.maintenance_plans
  end

  test "an unnamed propeller is named after its kind" do
    propeller = fit(@boat.equipment.new(name: ""), catalog_products(:max_prop_easy)).equipment

    assert_equal "Hélice", propeller.name
    assert_equal "Max-Prop Easy", propeller.make_and_model
    assert_equal 1, propeller.maintenance_plans.count
  end
end
