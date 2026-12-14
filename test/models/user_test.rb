require "test_helper"

class UserTest < ActiveSupport::TestCase
  def build_user(**attributes)
    User.new({ email_address: "skipper@example.com", password: "motdepasse" }.merge(attributes))
  end

  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "has sensible reminder defaults" do
    user = User.new
    assert_equal "Europe/Paris", user.time_zone
    assert_equal [ 30, 7 ], user.reminder_days
    assert_equal 10, user.hours_threshold_pct
    assert_not user.weekly_digest
  end

  test "is valid with defaults" do
    assert build_user.valid?
  end

  test "requires a well-formed, unique email_address" do
    assert_not build_user(email_address: "pas-un-email").valid?
    assert_not build_user(email_address: users(:one).email_address.upcase).valid?
  end

  test "requires a password of at least 8 characters" do
    assert_not build_user(password: "court").valid?
  end

  test "rejects unknown time zones" do
    assert_not build_user(time_zone: "Mars/Olympus").valid?
    assert build_user(time_zone: "America/Martinique").valid?
  end

  test "keeps hours_threshold_pct between 1 and 100" do
    assert_not build_user(hours_threshold_pct: 0).valid?
    assert_not build_user(hours_threshold_pct: 101).valid?
  end

  test "enforces hours_threshold_pct range in the database" do
    assert_raises(ActiveRecord::StatementInvalid) do
      users(:one).update_column(:hours_threshold_pct, 0)
    end
  end

  test "normalizes reminder_days" do
    user = build_user(reminder_days: [ "7", "", "30", "7" ])
    assert_equal [ 30, 7 ], user.reminder_days
  end

  test "rejects out of range reminder_days" do
    assert_not build_user(reminder_days: [ 0 ]).valid?
    assert_not build_user(reminder_days: [ 400 ]).valid?
  end

  test "today uses the user's time zone" do
    travel_to Time.utc(2026, 12, 31, 23, 30) do
      assert_equal Date.new(2027, 1, 1), build_user(time_zone: "Europe/Paris").today
      assert_equal Date.new(2026, 12, 31), build_user(time_zone: "America/Martinique").today
    end
  end

  test "theme follows the device by default and can be forced" do
    assert User.new.theme_auto?
    assert build_user(theme: "dark").theme_dark?
    assert_not build_user(theme: "sepia").valid?
  end

  test "destroy_with_password keeps the account when the password is wrong" do
    user = users(:one)

    assert_no_difference -> { User.count } do
      assert_not user.destroy_with_password("mauvais")
      assert_not user.destroy_with_password(nil)
    end
    assert_equal [ "Mot de passe incorrect : saisissez celui qui vous sert à vous connecter" ], user.errors.full_messages
  end

  test "destroy_with_password deletes the account and everything in it" do
    user = users(:one)
    boat_ids = user.boats.ids

    user.destroy_with_password("password")

    assert_not User.exists?(user.id)
    assert_empty Boat.where(id: boat_ids)
    assert_empty Equipment.where(boat_id: boat_ids)
    assert_empty MaintenanceTask.where(boat_id: boat_ids)
    assert_empty Intervention.where(boat_id: boat_ids)
    assert_empty Part.where(user_id: user.id)
    assert_empty Session.where(user_id: user.id)
    assert User.exists?(users(:two).id), "the other account is untouched"
    assert Boat.exists?(boats(:other_users_boat).id)
  end
end
