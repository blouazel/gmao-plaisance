require "test_helper"

class PlanPartTest < ActiveSupport::TestCase
  test "needs a name and a positive quantity" do
    part = maintenance_plans(:oil_change).plan_parts.new(name: " ", quantity: 0)

    assert_not part.valid?
    assert part.errors.added?(:name, :blank)
    assert part.errors.of_kind?(:quantity, :greater_than)
  end

  test "litres keep two decimals" do
    part = maintenance_plans(:oil_change).plan_parts.create!(name: "Liquide de refroidissement", quantity: "2.25", unit: :liter)

    assert_equal BigDecimal("2.25"), part.reload.quantity
  end

  test "rejects an unknown unit" do
    part = maintenance_plans(:oil_change).plan_parts.new(name: "Huile", quantity: 1, unit: "gallon")

    assert_not part.valid?
    assert part.errors.of_kind?(:unit, :inclusion)
  end
end
