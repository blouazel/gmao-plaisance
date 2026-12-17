require "test_helper"
require Rails.root.join("db/migrate/20261216180000_split_deck_hardware_from_running_rigging")

class SplitDeckHardwareFromRunningRiggingTest < ActiveSupport::TestCase
  setup do
    @template = catalog_boat_models(:sailboat)
    catalog_equipment_models(:sailboat_sails).update!(position: 2)
    # The sailboat template before the split.
    running_rigging = template_item("running_rigging", "Gréement courant et accastillage", category: :running_rigging, position: 1)
    sheets = template_item("sheets", "Écoutes", parent: running_rigging, position: 0)
    template_item("mainsheet", "Écoute de GV", parent: sheets, position: 0)
    winches = template_item("winches", "Winchs", parent: running_rigging, position: 1)
    template_item("mast_winch", "Winch de pied de mât", parent: winches, position: 0)
    template_item("cleats", "Taquets", parent: running_rigging, position: 2)
    template_item("vang", "Hale-bas", parent: running_rigging, position: 3)

    @boat = users(:one).boats.new(name: "Kraken", kind: :sailboat)
    assert Boat::Outfitting.new(@boat, boat_model_id: @template.id, equipment_model_ids: @template.equipment_models.ids).save
    @mast_winch = equipment_named("Winch de pied de mât")
    @intervention = @boat.interventions.create!(equipment: @mast_winch, title: "Entretien du winch", performed_on: Date.new(2026, 6, 1))
    # Added by the owner: under the winches, directly under the running rigging, and in a category of their choice.
    @electric_winch = @boat.equipment.create!(name: "Winch électrique", parent: equipment_named("Winchs"))
    @boat.equipment.create!(name: "Bout de spi", parent: equipment_named("Gréement courant et accastillage"))
    @harness_point = @boat.equipment.create!(name: "Point d'ancrage", parent: equipment_named("Taquets"))
    @harness_point.update_column(:category, Equipment.categories[:safety]) # chosen before categories followed the system
  end

  test "moves the deck hardware of existing boats to a system of its own, history included" do
    migrate :up

    assert_equal [ "Propulsion", "Gréement courant", "Accastillage", "Voiles" ], roots.map(&:name)
    running_rigging, deck_hardware = roots.values_at(1, 2)
    assert running_rigging.category_running_rigging?
    assert deck_hardware.category_deck_hardware?
    assert_equal [ "Bout de spi", "Écoutes", "Hale-bas" ], running_rigging.children.map(&:name)
    assert_equal [ "Winchs", "Taquets" ], deck_hardware.children.map(&:name)
    assert_equal [ "Winch de pied de mât", "Winch électrique" ], equipment_named("Winchs").children.map(&:name)

    assert_equal deck_hardware, @mast_winch.reload.ancestors.first
    assert @mast_winch.category_deck_hardware?
    assert @electric_winch.reload.category_deck_hardware?
    assert @harness_point.reload.category_safety?
    assert equipment_named("Écoute de GV").category_running_rigging?
    assert_equal [ @intervention ], @mast_winch.interventions

    item = deck_hardware.catalog_equipment_model
    assert_equal [ "deck_hardware", "Accastillage", "deck_hardware", nil ], [ item.key, item.name, item.category, item.parent_id ]
  end

  test "the shipped template then takes over the new system" do
    migrate :up
    Catalog.load

    deck_hardware = roots.find { |root| root.name == "Accastillage" }
    assert_equal "deck_hardware", deck_hardware.catalog_equipment_model.key
    assert_equal "deck_hardware", @template.equipment_models.find_by!(key: "winches").parent.key
    assert_equal "Gréement courant", @template.equipment_models.find_by!(key: "running_rigging").name
  end

  test "a boat without the template is left alone, and running it again changes nothing" do
    other = users(:one).boats.create!(name: "Sans gabarit", kind: :sailboat)
    other.equipment.create!(name: "Gréement courant et accastillage", category: :running_rigging)
    migrate :up

    assert_no_difference [ -> { Equipment.count }, -> { Catalog::EquipmentModel.count } ] do
      migrate :down
      migrate :up
      migrate :up
    end
    assert_equal [ "Gréement courant et accastillage" ], other.equipment.map(&:name)
    assert_equal [ "Propulsion", "Gréement courant", "Accastillage", "Voiles" ], roots.map(&:name)
  end

  test "rolling back puts everything back under the running rigging" do
    migrate :up
    migrate :down

    assert_equal [ "Propulsion", "Gréement courant et accastillage", "Voiles" ], roots.map(&:name)
    assert_equal [ "Bout de spi", "Écoutes", "Hale-bas", "Winchs", "Taquets" ], roots.second.children.map(&:name)
    assert @mast_winch.reload.category_running_rigging?
    assert @harness_point.reload.category_safety?
    assert_equal [ @intervention ], @mast_winch.interventions
    assert_nil @template.equipment_models.find_by(key: "deck_hardware")
    assert_equal "running_rigging", @template.equipment_models.find_by!(key: "winches").parent.key
  end

  private
    def template_item(key, name, parent: nil, category: nil, position: 0)
      @template.equipment_models.create!(key: key, name: name, parent: parent, category: category, position: position)
    end

    def equipment_named(name)
      @boat.equipment.find_by!(name: name)
    end

    def roots
      @boat.equipment.roots.in_tree_order.includes(:children).to_a
    end

    def migrate(direction)
      ActiveRecord::Migration.suppress_messages { SplitDeckHardwareFromRunningRigging.new.migrate(direction) }
      Equipment.reset_column_information
    end
end
