require "test_helper"

class StockMovementTest < ActiveSupport::TestCase
  setup do
    @part = parts(:oil_filter)
  end

  test "a purchase adds to the stock, in the same transaction" do
    movement = @part.stock_movements.create!(kind: :purchase, quantity: 3, occurred_on: Date.new(2026, 12, 1))

    assert_equal 5, @part.quantity_on_hand
    assert_equal 5, @part.reload.quantity_on_hand

    movement.update!(quantity: 4)
    assert_equal 6, @part.reload.quantity_on_hand

    movement.destroy!
    assert_equal 2, @part.reload.quantity_on_hand
  end

  test "a failed movement leaves the stock alone" do
    assert_raises(ActiveRecord::RecordInvalid) do
      @part.stock_movements.create!(kind: :purchase, quantity: -1, occurred_on: Date.new(2026, 12, 1))
    end
    assert_equal 2, @part.reload.quantity_on_hand
  end

  test "the stock is the sum of the movements" do
    Part.find_each do |part|
      assert_equal part.stock_movements.sum(:quantity), part.quantity_on_hand, part.name
    end
  end

  test "an inventory records the difference with the stock" do
    movement = @part.stock_movements.create!(kind: :adjustment, counted_quantity: "5", occurred_on: Date.new(2026, 12, 1))

    assert_equal 3, movement.quantity
    assert_equal 5, @part.reload.quantity_on_hand
  end

  test "pieces move by whole units, liters to the hundredth" do
    purchase = @part.stock_movements.new(kind: :purchase, quantity: "1.5", occurred_on: Date.new(2026, 12, 1))
    assert_not purchase.valid?
    assert purchase.errors.of_kind?(:quantity, :whole_units)

    count = @part.stock_movements.new(kind: :adjustment, counted_quantity: "0.5", occurred_on: Date.new(2026, 12, 1))
    assert_not count.valid?
    assert count.errors.of_kind?(:counted_quantity, :whole_units)
    assert_not count.errors.include?(:quantity)

    oil = parts(:oil).stock_movements.create!(kind: :adjustment, counted_quantity: "2.8", occurred_on: Date.new(2026, 12, 1))
    assert_equal BigDecimal("-0.2"), oil.quantity
    assert_equal BigDecimal("2.8"), parts(:oil).reload.quantity_on_hand
  end

  test "a consumption of pieces is whole" do
    movement = interventions(:oil_change_last_year).stock_movements.new(part: @part, used_quantity: "0.5")

    assert_not movement.valid?
    assert movement.errors.of_kind?(:quantity, :whole_units)
  end

  test "an inventory that finds what the stock says records nothing" do
    movement = @part.stock_movements.new(kind: :adjustment, counted_quantity: 2, occurred_on: Date.new(2026, 12, 1))

    assert_not movement.valid?
    assert movement.errors.of_kind?(:counted_quantity, :same_as_stock)
    assert_not movement.errors.include?(:quantity)
  end

  test "a consumption needs an intervention, and only a consumption has one" do
    consumption = @part.stock_movements.new(kind: :consumption, quantity: -1, occurred_on: Date.new(2026, 12, 1))
    assert_not consumption.valid?
    assert consumption.errors.of_kind?(:intervention, :blank)

    purchase = @part.stock_movements.new(kind: :purchase, quantity: 1, occurred_on: Date.new(2026, 12, 1), intervention: interventions(:impeller_replacement))
    purchase.validate
    assert purchase.consumption?, "a movement of an intervention is a consumption"
  end

  test "the database keeps the sign of each kind" do
    assert_raises(ActiveRecord::StatementInvalid) { @part.stock_movements.new(kind: :purchase, quantity: -1, occurred_on: Date.current).save!(validate: false) }
  end

  test "not in the future" do
    travel_to Time.zone.local(2026, 12, 12, 12) do
      movement = @part.stock_movements.new(kind: :purchase, quantity: 1, occurred_on: Date.new(2026, 12, 13))

      assert_not movement.valid?
      assert movement.errors.of_kind?(:occurred_on, :in_future)
    end
  end

  test "used quantity is the positive side of a consumption" do
    movement = stock_movements(:oil_used)
    assert_equal BigDecimal("5.5"), movement.used_quantity

    movement.used_quantity = "4,5"
    assert_equal BigDecimal("-4.5"), movement.quantity

    movement.used_quantity = "0"
    assert movement.marked_for_destruction?
  end

  test "a part used on a boat must be usable there" do
    intervention = interventions(:impeller_replacement) # Alizé
    movement = intervention.stock_movements.new(part: parts(:shaft_anode), used_quantity: 1) # Goéland's

    assert_not movement.valid?
    assert movement.errors.of_kind?(:part, :invalid)
    assert_not intervention.stock_movements.new(part: parts(:mistral_oil), used_quantity: 1).valid?
  end
end
