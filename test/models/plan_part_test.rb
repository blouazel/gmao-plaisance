require "test_helper"

class PlanPartTest < ActiveSupport::TestCase
  setup do
    @plan = maintenance_plans(:oil_change)
  end

  test "needs a part and a positive quantity" do
    plan_part = @plan.plan_parts.new(quantity: 0)

    assert_not plan_part.valid?
    assert plan_part.errors.added?(:part, :blank)
    assert plan_part.errors.of_kind?(:quantity, :greater_than)
  end

  test "takes its name and unit from the part" do
    assert_equal "Huile 15W40", plan_parts(:oil).name
    assert_equal "liter", plan_parts(:oil).unit
  end

  test "litres keep two decimals, pieces are whole" do
    coolant = users(:one).parts.create!(name: "Liquide de refroidissement", unit: :liter)
    plan_part = @plan.plan_parts.create!(part: coolant, quantity: "2.25")
    assert_equal BigDecimal("2.25"), plan_part.reload.quantity

    halved = @plan.plan_parts.new(part: parts(:impeller), quantity: "1.5")
    assert_not halved.valid?
    assert halved.errors.of_kind?(:quantity, :whole_units)
    assert @plan.plan_parts.new(part: parts(:impeller), quantity: "2").valid?
  end

  test "a new part counted by the piece takes a whole quantity" do
    plan_part = @plan.plan_parts.new(new_part_name: "Joint de bouchon", new_part_unit: "piece", quantity: "0.5")

    assert_not plan_part.valid?
    assert plan_part.errors.of_kind?(:quantity, :whole_units)
  end

  test "a new part is created in the common stock" do
    assert_difference -> { users(:one).parts.count } do
      @plan.plan_parts.create!(new_part_name: "  Joint de  bouchon ", new_part_unit: "piece", quantity: 1)
    end

    part = users(:one).parts.find_by!(name: "Joint de bouchon")
    assert part.common?
    assert_equal 0, part.quantity_on_hand
  end

  test "a new part with the name of an existing one reuses it" do
    plan_part = maintenance_plans(:rigging_check).plan_parts.create!(new_part_name: "huile 15w40", quantity: 1)

    assert_equal parts(:oil), plan_part.part
  end

  test "the same part only once per plan" do
    plan_part = @plan.plan_parts.new(part: parts(:oil), quantity: 1)

    assert_not plan_part.valid?
    assert plan_part.errors.of_kind?(:part_id, :taken)
  end

  test "a part of another boat or another account is refused" do
    assert_not @plan.plan_parts.new(part: parts(:shaft_anode), quantity: 1).valid?
    assert_not @plan.plan_parts.new(part: parts(:mistral_oil), quantity: 1).valid?
    assert @plan.plan_parts.new(part: parts(:impeller), quantity: 1).valid?
  end
end
