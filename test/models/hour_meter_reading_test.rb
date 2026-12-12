require "test_helper"

class HourMeterReadingTest < ActiveSupport::TestCase
  setup { travel_to Date.new(2026, 12, 12) }

  def reading(equipment: equipment(:port_engine), **attributes)
    equipment.hour_meter_readings.new(attributes)
  end

  test "accepts hours equal to or above the previous reading" do
    assert reading(read_on: Date.new(2026, 12, 1), hours: 1248).valid?
    assert reading(read_on: Date.new(2026, 12, 1), hours: 1300).valid?
  end

  test "refuses hours below the previous reading" do
    record = reading(read_on: Date.new(2026, 12, 1), hours: 1247)

    assert_not record.valid?
    assert record.errors.of_kind?(:hours, :below_previous)
    assert_equal "Heures inférieures au relevé précédent (1 248 h le 15/10/2026) : saisissez une valeur plus élevée",
      record.errors.full_messages_for(:hours).first.tr("  ", "  ")
  end

  test "a backdated reading must fit between its neighbours" do
    assert reading(read_on: Date.new(2026, 7, 1), hours: 1220).valid?

    too_low = reading(read_on: Date.new(2026, 7, 1), hours: 1199)
    assert_not too_low.valid?
    assert too_low.errors.of_kind?(:hours, :below_previous)

    too_high = reading(read_on: Date.new(2026, 7, 1), hours: 1249)
    assert_not too_high.valid?
    assert too_high.errors.of_kind?(:hours, :above_next)
  end

  test "readings of another engine do not count" do
    assert reading(equipment: equipment(:starboard_engine), read_on: Date.new(2026, 12, 1), hours: 1190).valid?
  end

  test "the first reading can be any positive value" do
    assert reading(equipment: equipment(:outboard), read_on: Date.new(2026, 12, 1), hours: 0).valid?
    assert_not reading(equipment: equipment(:outboard), read_on: Date.new(2026, 12, 1), hours: -1).valid?
    assert_not reading(equipment: equipment(:outboard), read_on: Date.new(2026, 12, 1), hours: 12.5).valid?
  end

  test "refuses a date in the future in the owner's time zone" do
    users(:one).update!(time_zone: "Pacific/Auckland")
    travel_to Time.utc(2026, 12, 12, 13, 0) # 13 December, 2 a.m. in Auckland

    assert reading(read_on: Date.new(2026, 12, 13), hours: 1250).valid?
    assert_not reading(read_on: Date.new(2026, 12, 14), hours: 1250).valid?
  end

  test "requires equipment with an hour meter" do
    record = reading(equipment: equipment(:propulsion), read_on: Date.new(2026, 12, 1), hours: 10)

    assert_not record.valid?
    assert record.errors.of_kind?(:equipment, :no_hour_meter)
  end

  test "save_in_sequence saves a valid reading" do
    record = reading(read_on: Date.new(2026, 12, 1), hours: 1260)

    assert record.save_in_sequence
    assert_equal 1260, equipment(:port_engine).reload.current_hours
  end

  test "a second reading on the same day cannot go backwards" do
    engine = equipment(:port_engine)
    engine.hour_meter_readings.create!(read_on: Date.new(2026, 12, 1), hours: 1255)

    assert_not reading(read_on: Date.new(2026, 12, 1), hours: 1251).valid?
    engine.hour_meter_readings.create!(read_on: Date.new(2026, 12, 1), hours: 1258)
    assert_equal 1258, engine.current_hours
  end

  test "formats hours with a French thousands separator" do
    assert_equal "1\u00A0248\u00A0h", HourMeterReading.format_hours(1248)
    assert_nil HourMeterReading.format_hours(nil)
  end
end
