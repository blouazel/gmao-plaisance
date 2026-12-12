require "test_helper"

class BoatTest < ActiveSupport::TestCase
  test "valid with a name and a kind" do
    boat = users(:one).boats.new(name: "Kraken", kind: :motorboat)

    assert boat.valid?
    assert boat.motorboat?
  end

  test "requires a name" do
    boat = users(:one).boats.new(kind: :sailboat, name: "  ")

    assert_not boat.valid?
    assert boat.errors.added?(:name, :blank)
  end

  test "rejects an unknown kind" do
    boat = users(:one).boats.new(name: "Kraken", kind: "submarine")

    assert_not boat.valid?
    assert boat.errors.of_kind?(:kind, :inclusion)
  end

  test "checks year and length" do
    boat = users(:one).boats.new(name: "Kraken", kind: :sailboat, year: 1700, length_m: 0)

    assert_not boat.valid?
    assert boat.errors.of_kind?(:year, :in)
    assert boat.errors.of_kind?(:length_m, :greater_than)
  end

  test "squishes text and turns blanks into nil" do
    boat = Boat.new(name: "  Alizé   II ", builder: "")

    assert_equal "Alizé II", boat.name
    assert_nil boat.builder
  end

  test "the database refuses a boat without a name" do
    assert_raises(ActiveRecord::NotNullViolation) do
      Boat.insert!({ user_id: users(:one).id, kind: 0, name: nil })
    end
  end

  test "hour meters lists hour-tracked equipment, port before starboard" do
    assert_equal [ equipment(:port_engine), equipment(:starboard_engine) ], boats(:alize).hour_meters
  end

  test "destroying a boat removes its equipment tree and readings" do
    boat = boats(:alize)

    assert_difference -> { Equipment.count } => -5, -> { HourMeterReading.count } => -3 do
      boat.destroy!
    end
  end
end
