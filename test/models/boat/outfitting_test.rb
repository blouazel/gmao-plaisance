require "test_helper"

class Boat::OutfittingTest < ActiveSupport::TestCase
  setup { @boat = users(:one).boats.new(kind: :sailboat, name: "Kraken") }

  def outfit(**attributes)
    Boat::Outfitting.new(@boat, attributes).tap { |outfitting| assert outfitting.save }
  end

  def ids(*names) = names.map { |name| catalog_equipment_models(name).id }

  def tree
    @boat.equipment.reload.map { |item| [ item.parent&.display_name, item.display_name, item.category, item.side ] }
  end

  test "defaults to the template of the boat's kind with its preselected items" do
    outfitting = Boat::Outfitting.default_for(@boat)

    assert_equal catalog_boat_models(:sailboat), outfitting.boat_model
    assert_equal ids(:sailboat_propulsion, :sailboat_engine, :sailboat_raw_water_pump, :sailboat_propeller,
      :sailboat_sails, :sailboat_mainsail).sort, outfitting.selected_ids.sort
    assert_equal 1, outfitting.engine_count

    @boat.kind = :motorboat
    assert_equal catalog_boat_models(:motorboat), Boat::Outfitting.default_for(@boat).boat_model
  end

  test "copies the checked items with their tree, category and hour meter" do
    outfit(boat_model_id: catalog_boat_models(:sailboat).id,
      equipment_model_ids: ids(:sailboat_propulsion, :sailboat_engine, :sailboat_raw_water_pump, :sailboat_sails, :sailboat_spinnaker))

    assert @boat.persisted?
    assert_equal catalog_boat_models(:sailboat), @boat.catalog_boat_model
    assert_equal [
      [ "", "Propulsion", "propulsion", nil ],
      [ "", "Voiles", "sails", nil ],
      [ "Moteur", "Pompe à eau de mer", "propulsion", nil ],
      [ "Propulsion", "Moteur", "propulsion", nil ],
      [ "Voiles", "Spinnaker", "sails", nil ]
    ], tree.map { |parent, *rest| [ parent.to_s, *rest ] }.sort

    engine = @boat.equipment.find_by!(name: "Moteur")
    assert engine.tracks_hours?
    assert_equal catalog_equipment_models(:sailboat_engine), engine.catalog_equipment_model
  end

  test "skips an item whose parent is not checked" do
    outfit(boat_model_id: catalog_boat_models(:sailboat).id,
      equipment_model_ids: ids(:sailboat_raw_water_pump, :sailboat_sails, :sailboat_mainsail).map(&:to_s))

    assert_equal [ "Grand-voile", "Voiles" ], @boat.equipment.reload.map(&:name).sort
  end

  test "with two engines, copies per-engine items port and starboard with everything under them" do
    outfit(boat_model_id: catalog_boat_models(:sailboat).id, engine_count: "2",
      equipment_model_ids: ids(:sailboat_propulsion, :sailboat_engine, :sailboat_raw_water_pump, :sailboat_propeller))

    assert_equal [
      [ "Moteur bâbord", "Pompe à eau de mer", "propulsion", nil ],
      [ "Moteur tribord", "Pompe à eau de mer", "propulsion", nil ],
      [ "Propulsion", "Hélice bâbord", "propulsion", "port" ],
      [ "Propulsion", "Hélice tribord", "propulsion", "starboard" ],
      [ "Propulsion", "Moteur bâbord", "propulsion", "port" ],
      [ "Propulsion", "Moteur tribord", "propulsion", "starboard" ]
    ], tree.select(&:first).sort
    assert_equal 2, @boat.hour_meters.size
  end

  test "the form shows the usual items of the other templates" do
    outfitting = Boat::Outfitting.new(@boat, boat_model_id: catalog_boat_models(:sailboat).id, equipment_model_ids: [ "" ])

    assert_not outfitting.selected?(catalog_equipment_models(:sailboat_propulsion))
    assert outfitting.selected?(catalog_equipment_models(:motorboat_engine))
  end

  test "without a list of items, copies the usual ones" do
    outfit(boat_model_id: catalog_boat_models(:sailboat).id)

    assert_equal [ "Grand-voile", "Hélice", "Moteur", "Pompe à eau de mer", "Propulsion", "Voiles" ], @boat.equipment.map(&:name).sort
  end

  test "an unknown engine count falls back to one" do
    assert_equal 1, Boat::Outfitting.new(@boat, engine_count: "7").engine_count
  end

  test "without a template, creates the boat alone" do
    outfit(boat_model_id: "", equipment_model_ids: ids(:sailboat_propulsion))

    assert @boat.persisted?
    assert_nil @boat.catalog_boat_model
    assert_empty @boat.equipment
  end

  test "ignores items of another template" do
    outfit(boat_model_id: catalog_boat_models(:motorboat).id, equipment_model_ids: ids(:sailboat_propulsion, :motorboat_propulsion))

    assert_equal [ catalog_equipment_models(:motorboat_propulsion) ], @boat.equipment.map(&:catalog_equipment_model)
  end

  test "an invalid boat is not saved and nothing is copied" do
    @boat.name = ""
    outfitting = Boat::Outfitting.new(@boat, boat_model_id: catalog_boat_models(:sailboat).id, equipment_model_ids: ids(:sailboat_propulsion))

    assert_no_difference -> { Equipment.count } do
      assert_not outfitting.save
    end
    assert outfitting.errors.of_kind?(:name, :blank)
  end

  test "gives each engine copied the plans of the engine chosen in the catalog" do
    engine_model = catalog_products(:yanmar_3ym30)

    assert_difference -> { users(:one).parts.count }, 1 do # the oil; the filter is already in stock
      outfit(boat_model_id: catalog_boat_models(:sailboat).id, engine_count: 2, engine_model_id: engine_model.id,
        equipment_model_ids: ids(:sailboat_propulsion, :sailboat_engine, :sailboat_raw_water_pump))
    end

    engines = @boat.equipment.where(catalog_equipment_model: catalog_equipment_models(:sailboat_engine)).to_a
    assert_equal 2, engines.size
    engines.each do |engine|
      assert_equal engine_model, engine.catalog_product
      assert_equal [ "Yanmar", "3YM30" ], [ engine.brand, engine.model_ref ]
      assert_equal 3, engine.maintenance_plans.count
    end
    assert_empty @boat.equipment.find_by!(name: "Pompe à eau de mer").maintenance_plans
  end

  test "gives each item copied the plans of its template item" do
    catalog_equipment_models(:sailboat_mainsail).maintenance_plans.create!(key: "service", title: "Révision de la GV", interval_months: 24)

    travel_to Date.new(2026, 12, 15) do
      outfit(boat_model_id: catalog_boat_models(:sailboat).id, equipment_model_ids: ids(:sailboat_sails, :sailboat_mainsail))
    end

    plan = @boat.equipment.find_by!(name: "Grand-voile").maintenance_plans.sole
    assert_equal [ "Révision de la GV", 24 ], [ plan.title, plan.interval_months ]
    assert_equal Date.new(2028, 12, 15), plan.open_task.due_on
    assert_empty @boat.equipment.find_by!(name: "Voiles").maintenance_plans
  end
end
