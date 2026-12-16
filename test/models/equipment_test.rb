require "test_helper"

class EquipmentTest < ActiveSupport::TestCase
  test "display name adds the side for port and starboard engines" do
    assert_equal "Moteur bâbord", equipment(:port_engine).display_name
    assert_equal "Moteur tribord", equipment(:starboard_engine).display_name
    assert_equal "Propulsion", equipment(:propulsion).display_name
    assert_equal "Moteur", Equipment.new(name: "Moteur", side: :center).display_name
  end

  test "make and model" do
    assert_equal "Yanmar 3YM30", equipment(:port_engine).make_and_model
    assert_nil equipment(:propulsion).make_and_model
  end

  test "tree navigation" do
    assert_equal [ equipment(:propulsion), equipment(:port_engine) ], equipment(:impeller).ancestors
    assert_equal 2, equipment(:impeller).depth
    assert_equal [ equipment(:port_engine), equipment(:starboard_engine) ].sort_by(&:id), equipment(:propulsion).children.sort_by(&:id)
    assert_equal [ equipment(:propulsion), equipment(:rigging) ], boats(:alize).root_equipment
  end

  test "rejects an unknown side" do
    item = boats(:alize).equipment.new(name: "Moteur", side: "aft")

    assert_not item.valid?
    assert item.errors.of_kind?(:side, :inclusion)
  end

  test "parent must belong to the same boat" do
    item = boats(:alize).equipment.new(name: "Turbine", parent: equipment(:mistral_engine))

    assert_not item.valid?
    assert item.errors.of_kind?(:parent, :invalid)
  end

  test "the database refuses a parent from another boat" do
    assert_raises(ActiveRecord::InvalidForeignKey) do
      equipment(:impeller).update_column(:parent_id, equipment(:mistral_engine).id)
    end
  end

  test "cannot be moved under itself or one of its descendants" do
    propulsion = equipment(:propulsion)

    propulsion.parent = equipment(:impeller)
    assert_not propulsion.valid?
    assert propulsion.errors.of_kind?(:parent, :descendant)

    propulsion.parent = propulsion
    assert_not propulsion.valid?
  end

  test "possible parents exclude the item and its descendants" do
    assert_equal [ equipment(:rigging) ], equipment(:propulsion).possible_parents
    assert_includes boats(:alize).equipment.new.possible_parents, equipment(:impeller)
  end

  test "current hours is the latest reading" do
    assert_equal 1248, equipment(:port_engine).current_hours
    assert_nil equipment(:outboard).current_hours
  end

  test "destroying an item destroys its children and their readings" do
    assert_difference -> { Equipment.count } => -4, -> { HourMeterReading.count } => -3 do
      equipment(:propulsion).destroy!
    end
  end

  test "an item under a system always takes the system's category" do
    alternator = boats(:alize).equipment.create!(name: "Alternateur", parent: equipment(:port_engine))
    assert alternator.category_propulsion?

    battery = boats(:alize).equipment.create!(name: "Batterie moteur", parent: equipment(:port_engine), category: :electrical)
    assert battery.category_propulsion?

    assert_nil boats(:alize).equipment.create!(name: "Divers").category
    assert boats(:alize).equipment.create!(name: "Électricité", category: :electrical).category_electrical?
  end

  test "a moved item takes its new system's category, with everything under it" do
    engine, impeller = equipment(:port_engine), equipment(:impeller)

    engine.update!(parent: equipment(:rigging))

    assert engine.category_standing_rigging?
    assert impeller.reload.category_standing_rigging?
  end

  test "changing a system's category changes it for everything under it" do
    equipment(:propulsion).update!(category: :electrical)

    assert_equal %w[electrical], %i[port_engine starboard_engine impeller].map { equipment(it).reload.category }.uniq
  end

  test "a system taken out of the tree keeps its category" do
    engine = equipment(:port_engine)
    engine.update!(parent: nil)
    assert engine.category_propulsion?

    engine.update!(category: :comfort)
    assert equipment(:impeller).reload.category_comfort?
  end

  test "category has a French name" do
    assert_equal "Gréement dormant", equipment(:rigging).category_name
    assert_nil equipment(:outboard).category_name
  end

  test "rejects an unknown category" do
    item = boats(:alize).equipment.new(name: "Radar", category: "radar")

    assert_not item.valid?
    assert item.errors.of_kind?(:category, :inclusion)
  end

  test "the database refuses an unknown category" do
    assert_raises(ActiveRecord::StatementInvalid) { equipment(:rigging).update_column(:category, 14) }
  end

  test "documents: PDF or images" do
    item = equipment(:port_engine)
    item.documents.attach(fixture_file_upload("invoice.pdf", "application/pdf"), fixture_file_upload("photo.jpg", "image/jpeg"))
    assert item.valid?

    item.documents.attach(fixture_file_upload("notes.txt", "text/plain"))
    assert item.tap(&:validate).errors.of_kind?(:documents, :content_type)
  end

  test "subtree ids: the equipment and everything under it" do
    assert_equal [ equipment(:propulsion), equipment(:port_engine), equipment(:starboard_engine), equipment(:impeller) ].map(&:id).sort,
      equipment(:propulsion).subtree_ids.sort
    assert_equal [ equipment(:rigging).id ], equipment(:rigging).subtree_ids
  end

  test "catalog_kind and catalog_fittable?: engines and propellers not linked to the catalog yet" do
    boat = boats(:alize)
    assert_equal "engine", equipment(:port_engine).catalog_kind
    assert_equal "engine", boat.equipment.new(name: "Moteur").catalog_kind
    assert_equal "engine", boat.equipment.new(name: "Hors-bord Yamaha").catalog_kind
    assert_equal "engine", boat.equipment.new(name: "Pompe", catalog_equipment_model: catalog_equipment_models(:sailboat_engine)).catalog_kind
    assert_equal "propeller", boat.equipment.new(name: "Hélice tripale").catalog_kind
    assert_equal "propeller", boat.equipment.new(name: "Max", catalog_equipment_model: catalog_equipment_models(:sailboat_propeller)).catalog_kind
    assert_nil boat.equipment.new(name: "Guindeau").catalog_kind

    assert boat.equipment.new(name: "Hélice").catalog_fittable?
    assert_not boat.equipment.new(name: "Guindeau").catalog_fittable?
    assert_not boat.equipment.new(name: "Moteur", catalog_product: catalog_products(:yanmar_3ym30)).catalog_fittable?
  end

  test "hours per day: average over the year before the latest reading" do
    assert_in_delta 48.0 / 197, equipment(:port_engine).hours_per_day
  end

  test "hours per day: unknown with a single reading" do
    assert_nil equipment(:starboard_engine).hours_per_day
    assert_nil equipment(:outboard).hours_per_day
  end

  test "hours per day: unknown when the readings span less than a month" do
    engine = equipment(:starboard_engine)
    engine.hour_meter_readings.create!(read_on: Date.new(2026, 10, 1), hours: 1170)

    assert_nil engine.reload.hours_per_day
  end

  test "hours per day: unknown when the engine has not run" do
    engine = equipment(:starboard_engine)
    engine.hour_meter_readings.create!(read_on: Date.new(2026, 8, 1), hours: 1180)

    assert_nil engine.reload.hours_per_day
  end

  test "hours per day: readings older than a year are left out" do
    engine = equipment(:port_engine)
    engine.hour_meter_readings.create!(read_on: Date.new(2025, 1, 1), hours: 500)

    assert_in_delta 48.0 / 197, engine.reload.hours_per_day
  end
end
