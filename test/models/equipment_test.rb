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

  test "a new item takes its parent's category unless one is chosen" do
    alternator = boats(:alize).equipment.create!(name: "Alternateur", parent: equipment(:port_engine))
    assert alternator.category_propulsion?

    battery = boats(:alize).equipment.create!(name: "Batterie moteur", parent: equipment(:port_engine), category: :electrical)
    assert battery.category_electrical?

    assert_nil boats(:alize).equipment.create!(name: "Divers").category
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
    assert_raises(ActiveRecord::StatementInvalid) { equipment(:rigging).update_column(:category, 13) }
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

  test "engine_fittable? for an engine not linked to the catalog yet, hour meter or not" do
    boat = boats(:alize)
    assert equipment(:port_engine).engine_fittable?
    assert boat.equipment.new(name: "Moteur").engine_fittable?
    assert boat.equipment.new(name: "Hors-bord Yamaha").engine_fittable?
    assert boat.equipment.new(name: "Pompe", catalog_equipment_model: catalog_equipment_models(:sailboat_engine)).engine_fittable?
    assert_not boat.equipment.new(name: "Hélice").engine_fittable?
    assert_not boat.equipment.new(name: "Moteur", tracks_hours: true, catalog_engine_model: catalog_engine_models(:yanmar_3ym30)).engine_fittable?
  end
end
