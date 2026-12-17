require "test_helper"
require Rails.root.join("db/migrate/20261217110000_count_pieces_in_whole_units")

class CountPiecesInWholeUnitsTest < ActiveSupport::TestCase
  setup do
    migrate(:down)
  end

  teardown do
    migrate(:up) unless constraint?("parts_pieces_whole")
  end

  test "rounds the fractions of pieces, keeps those of liters, then guards them in the database" do
    filter = parts(:oil_filter)
    half = filter.stock_movements.create!(kind: :purchase, quantity: 3, occurred_on: Date.new(2026, 12, 1))
    half.update_column(:quantity, 2.5)
    tiny = filter.stock_movements.create!(kind: :adjustment, quantity: -1, occurred_on: Date.new(2026, 12, 1))
    tiny.update_column(:quantity, -0.3)
    filter.update_columns(quantity_on_hand: filter.stock_movements.sum(:quantity), reorder_threshold: 1.5)
    plan_parts(:oil_filter).update_column(:quantity, 0.4)

    migrate(:up)

    assert_equal 3, half.reload.quantity
    assert_equal(-1, tiny.reload.quantity, "rounded to zero, kept as one piece")
    assert_equal filter.stock_movements.sum(:quantity), filter.reload.quantity_on_hand
    assert_equal 4, filter.quantity_on_hand
    assert_equal 2, filter.reorder_threshold
    assert_equal 1, plan_parts(:oil_filter).reload.quantity
    assert_equal BigDecimal("5.5"), plan_parts(:oil).reload.quantity, "liters keep their decimals"
    assert_equal 3, parts(:oil).reload.quantity_on_hand
    assert_raises(ActiveRecord::StatementInvalid) do
      Part.transaction(requires_new: true) { filter.update_column(:reorder_threshold, 1.5) }
    end
  end

  test "rolling back drops the constraints, migrating again puts them back" do
    assert_not constraint?("parts_pieces_whole")
    migrate(:up)
    assert constraint?("parts_pieces_whole")
    assert constraint?("catalog_plan_parts_pieces_whole", table: :catalog_plan_parts)
  end

  private
    def migrate(direction)
      ActiveRecord::Migration.suppress_messages { CountPiecesInWholeUnits.new.migrate(direction) }
    end

    def constraint?(name, table: :parts)
      ActiveRecord::Base.connection.check_constraints(table).any? { |constraint| constraint.name == name }
    end
end
