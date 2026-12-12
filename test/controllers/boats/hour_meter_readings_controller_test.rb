require "test_helper"

class Boats::HourMeterReadingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @boat, @engine = boats(:alize), equipment(:port_engine)
    travel_to Date.new(2026, 12, 12)
  end

  test "new shows the last reading and defaults to today" do
    get new_boat_equipment_hour_meter_reading_path(@boat, @engine)

    assert_response :success
    assert_select "#last-reading", /1[[:space:]]248[[:space:]]h le 15 octobre 2026/
    assert_select "input[name='hour_meter_reading[read_on]'][value='2026-12-12']"
  end

  test "create" do
    assert_difference -> { @engine.hour_meter_readings.count } do
      post boat_equipment_hour_meter_readings_path(@boat, @engine), params: { hour_meter_reading: { read_on: "2026-12-12", hours: 1262 } }
    end

    assert_redirected_to boat_path(@boat)
    assert_equal 1262, @engine.current_hours
  end

  test "create refuses hours below the previous reading" do
    assert_no_difference -> { HourMeterReading.count } do
      post boat_equipment_hour_meter_readings_path(@boat, @engine), params: { hour_meter_reading: { read_on: "2026-12-12", hours: 1000 } }
    end

    assert_response :unprocessable_entity
    assert_select ".form-errors", /inférieures au relevé précédent/
  end

  test "destroy" do
    assert_difference -> { @engine.hour_meter_readings.count }, -1 do
      delete boat_equipment_hour_meter_reading_path(@boat, @engine, hour_meter_readings(:port_autumn))
    end
    assert_redirected_to boat_equipment_path(@boat, @engine)
  end

  test "readings of another account are out of reach" do
    other_boat, other_engine = boats(:other_users_boat), equipment(:mistral_engine)

    post boat_equipment_hour_meter_readings_path(other_boat, other_engine), params: { hour_meter_reading: { read_on: "2026-12-12", hours: 400 } }
    assert_response :not_found

    post boat_equipment_hour_meter_readings_path(@boat, other_engine), params: { hour_meter_reading: { read_on: "2026-12-12", hours: 400 } }
    assert_response :not_found

    assert_no_difference -> { HourMeterReading.count } do
      delete boat_equipment_hour_meter_reading_path(@boat, @engine, hour_meter_readings(:mistral_reading))
    end
    assert_response :not_found
  end
end
