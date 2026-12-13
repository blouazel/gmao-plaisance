require "test_helper"

class Part::ShoppingListTest < ActiveSupport::TestCase
  setup { travel_to Date.new(2026, 12, 12) }

  test "parts below their threshold and parts the urgent tasks need beyond the stock" do
    list = Part::ShoppingList.new(users(:one))

    assert_equal [ parts(:oil) ], list.map(&:part)
    entry = list.entry_for(parts(:oil))
    assert entry.below_threshold?
    assert_equal BigDecimal("5.5"), entry.required
    assert_equal BigDecimal("2.5"), entry.shortfall # 5,5 L for the overdue oil change, 3 L in stock
    assert_equal [ maintenance_tasks(:oil_change) ], entry.tasks
  end

  test "a part needed by an urgent task joins the list when the stock is short" do
    parts(:oil_filter).update_columns(quantity_on_hand: 0, reorder_threshold: nil)

    entry = Part::ShoppingList.new(users(:one)).entry_for(parts(:oil_filter))
    assert_not entry.below_threshold?
    assert_equal 1, entry.shortfall
  end

  test "tasks not due soon need nothing yet" do
    maintenance_tasks(:oil_change).update_columns(due_on: Date.new(2027, 6, 1), due_hours: 2000)

    entry = Part::ShoppingList.new(users(:one)).entry_for(parts(:oil))
    assert_equal 0, entry.required
    assert entry.below_threshold?, "still below its threshold"
  end

  test "for a boat: its tasks, the common stock and its own parts" do
    parts(:shaft_anode).update_columns(quantity_on_hand: 1)

    assert_equal [ parts(:shaft_anode), parts(:oil) ], Part::ShoppingList.new(users(:one)).map(&:part)
    assert_equal [ parts(:oil) ], Part::ShoppingList.new(users(:one), boat: boats(:alize)).map(&:part)

    goeland = Part::ShoppingList.new(users(:one), boat: boats(:goeland))
    assert_equal [ parts(:shaft_anode), parts(:oil) ], goeland.map(&:part)
    assert_equal 0, goeland.entry_for(parts(:oil)).required, "Alizé's oil change is not Goéland's"
  end

  test "another account's list is its own" do
    assert_empty Part::ShoppingList.new(users(:two)).entries
  end
end
