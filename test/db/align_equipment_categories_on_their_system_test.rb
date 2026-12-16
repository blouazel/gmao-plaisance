require "test_helper"
require Rails.root.join("db/migrate/20261216190000_align_equipment_categories_on_their_system")

class AlignEquipmentCategoriesOnTheirSystemTest < ActiveSupport::TestCase
  test "every item takes the category of its system" do
    # Chosen by hand, or left empty, before categories followed the system.
    equipment(:port_engine).update_column(:category, Equipment.categories[:electrical])
    equipment(:impeller).update_column(:category, nil)
    loose = boats(:goeland).equipment.create!(name: "Nourrice", parent: equipment(:outboard))
    loose.update_column(:category, Equipment.categories[:plumbing])

    ActiveRecord::Migration.suppress_messages { AlignEquipmentCategoriesOnTheirSystem.new.migrate(:up) }

    assert_equal %w[propulsion], %i[port_engine starboard_engine impeller].map { equipment(it).reload.category }.uniq
    assert_nil loose.reload.category
    assert equipment(:rigging).reload.category_standing_rigging?
  end
end
