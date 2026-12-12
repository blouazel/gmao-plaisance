require "test_helper"

class Catalog::EquipmentModelTest < ActiveSupport::TestCase
  test "a system needs a category" do
    item = catalog_boat_models(:sailboat).equipment_models.new(key: "misc", name: "Divers")
    assert item.invalid?
    assert item.errors.of_kind?(:category, :blank)
  end

  test "keys are unique within a template" do
    item = catalog_boat_models(:sailboat).equipment_models.new(key: "engine", name: "Moteur", parent: catalog_equipment_models(:sailboat_propulsion))
    assert item.invalid?
    assert item.errors.of_kind?(:key, :taken)
    assert catalog_boat_models(:motorboat).equipment_models.new(key: "spinnaker", name: "Spi", category: "sails").valid?
  end

  test "the parent belongs to the same template" do
    item = catalog_boat_models(:motorboat).equipment_models.new(key: "x", name: "X", parent: catalog_equipment_models(:sailboat_propulsion))
    assert item.invalid?
    assert item.errors.of_kind?(:parent, :invalid)
  end
end
