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
      [ "Moteur", "Pompe à eau de mer (turbine)", "propulsion", nil ],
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
      [ "Moteur bâbord", "Pompe à eau de mer (turbine)", "propulsion", nil ],
      [ "Moteur tribord", "Pompe à eau de mer (turbine)", "propulsion", nil ],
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

    assert_equal [ "Grand-voile", "Hélice", "Moteur", "Pompe à eau de mer (turbine)", "Propulsion", "Voiles" ], @boat.equipment.map(&:name).sort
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
end
