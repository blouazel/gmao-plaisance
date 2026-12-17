require "test_helper"

class Equipment::SparePartsTest < ActiveSupport::TestCase
  test "lists the parts kept for the equipment and those its plans use, each once" do
    engine = equipment(:port_engine)
    engine.equipment_parts.create!(part: parts(:oil_filter))

    entries = Equipment::SpareParts.new(engine).to_a

    assert_equal [ "Filtre à huile", "Huile 15W40" ], entries.map { |entry| entry.part.name }
    filter, oil = entries
    assert filter.link
    assert_equal [ "Vidange huile moteur" ], filter.plans
    assert_nil oil.link
    assert_equal [ "Vidange huile moteur" ], oil.plans
  end

  test "a part only kept for the equipment has no plan" do
    entry = Equipment::SpareParts.new(equipment(:impeller)).sole

    assert_equal parts(:impeller), entry.part
    assert_equal equipment_parts(:impeller), entry.link
    assert_empty entry.plans
  end

  test "attachable parts are the ones usable on the boat and not attached yet" do
    names = Equipment::SpareParts.new(equipment(:impeller)).attachable_parts.map(&:name)

    assert_includes names, "Filtre à huile"
    assert_not_includes names, "Turbine Jabsco"
    assert_not_includes names, "Anode d'arbre"
    assert_not_includes names, "Huile 10W30"
  end
end
