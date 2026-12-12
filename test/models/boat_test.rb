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

  test "season dates default to 15 October and 1 April, and keep only day and month" do
    boat = users(:one).boats.create!(name: "Kraken", kind: :sailboat, wintering_on: Date.new(2026, 11, 2))

    assert_equal Date.new(2000, 11, 2), boat.wintering_on
    assert_equal Date.new(2000, 4, 1), boat.recommissioning_on
  end

  test "next season date: the closest occurrence was done, the next one is a year later" do
    boat = boats(:alize)

    # Wintering due 15 October 2026, done early, on time or late.
    assert_equal Date.new(2027, 10, 15), boat.next_season_date(:wintering, after: Date.new(2026, 10, 1))
    assert_equal Date.new(2027, 10, 15), boat.next_season_date(:wintering, after: Date.new(2026, 10, 15))
    assert_equal Date.new(2027, 10, 15), boat.next_season_date(:wintering, after: Date.new(2026, 12, 20))
    assert_equal Date.new(2027, 10, 15), boat.next_season_date(:wintering, after: Date.new(2027, 2, 1))
    # Recommissioning on 1 April: done in March or in May.
    assert_equal Date.new(2027, 4, 1), boat.next_season_date(:recommissioning, after: Date.new(2026, 3, 10))
    assert_equal Date.new(2027, 4, 1), boat.next_season_date(:recommissioning, after: Date.new(2026, 5, 20))
  end

  test "next season date follows the boat's own dates" do
    boat = boats(:alize)
    boat.update!(wintering_on: Date.new(2000, 11, 30))

    assert_equal Date.new(2027, 11, 30), boat.next_season_date(:wintering, after: Date.new(2026, 11, 28))
  end

  test "season date on or after a day" do
    boat = boats(:alize)

    assert_equal Date.new(2026, 10, 15), boat.season_date_on_or_after(:wintering, Date.new(2026, 10, 15))
    assert_equal Date.new(2027, 10, 15), boat.season_date_on_or_after(:wintering, Date.new(2026, 10, 16))
    assert_equal Date.new(2027, 4, 1), boat.season_date_on_or_after(:recommissioning, Date.new(2026, 12, 12))
  end

  test "29 February falls on the 28th in a common year" do
    boat = boats(:alize)
    boat.update!(recommissioning_on: Date.new(2024, 2, 29))

    assert_equal Date.new(2027, 2, 28), boat.season_date_on_or_after(:recommissioning, Date.new(2026, 12, 12))
    assert_equal Date.new(2028, 2, 29), boat.next_season_date(:recommissioning, after: Date.new(2027, 2, 28))
  end

  test "changing a season date reschedules the open seasonal tasks only" do
    travel_to Date.new(2026, 12, 12)
    boat = boats(:alize)

    boat.update!(wintering_on: Date.new(2000, 10, 1))

    assert_equal Date.new(2027, 10, 1), maintenance_tasks(:wintering).reload.due_on
    assert_equal Date.new(2026, 11, 20), maintenance_tasks(:oil_change).reload.due_on
  end

  test "a photo, which must be an image, and can be removed" do
    boat = boats(:alize)
    boat.photo.attach(fixture_file_upload("notes.txt", "text/plain"))
    assert boat.tap(&:validate).errors.of_kind?(:photo, :content_type)

    boat.photo.attach(fixture_file_upload("photo.jpg", "image/jpeg"))
    boat.save!
    assert boat.reload.photo.attached?

    boat.update!(remove_photo: true)
    assert_not boat.reload.photo.attached?
  end

  test "destroying a boat destroys its journal" do
    assert_difference -> { Intervention.count }, -3 do
      boats(:alize).destroy!
    end
  end
end
