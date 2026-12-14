require "test_helper"

class ReminderSettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "requires a session" do
    sign_out
    get edit_reminder_settings_path
    assert_redirected_to new_session_path
  end

  test "edit shows the settings and the account's boats only" do
    get edit_reminder_settings_path

    assert_response :success
    assert_select "input[name='user[reminder_days][]'][value='30']"
    assert_select "input[name='user[reminder_days][]'][value='7']"
    assert_select "label", text: "Alizé"
    assert_select "label", text: "Mistral", count: 0
  end

  test "update saves the delays, threshold, digest and boats" do
    patch reminder_settings_path, params: { user: {
      reminders_enabled: "1", reminder_days: [ "7", "", "45" ], hours_threshold_pct: "15", weekly_digest: "1",
      boat_ids: [ "", boats(:goeland).id.to_s, boats(:other_users_boat).id.to_s ]
    } }

    assert_redirected_to edit_reminder_settings_path
    @user.reload
    assert_equal [ 45, 7 ], @user.reminder_days
    assert_equal 15, @user.hours_threshold_pct
    assert @user.weekly_digest?
    assert_not boats(:alize).reload.reminders_enabled?
    assert boats(:goeland).reload.reminders_enabled?
    assert boats(:other_users_boat).reload.reminders_enabled?, "another account's boat is left alone"
  end

  test "update switches every boat off when none is checked" do
    patch reminder_settings_path, params: { user: { reminders_enabled: "0", hours_threshold_pct: "10", boat_ids: [ "" ] } }

    assert_not @user.reload.reminders_enabled?
    assert_not boats(:alize).reload.reminders_enabled?
  end

  test "update rejects invalid values and changes nothing" do
    patch reminder_settings_path, params: { user: { reminder_days: [ "400" ], hours_threshold_pct: "0", boat_ids: [ "" ] } }

    assert_response :unprocessable_entity
    assert_equal [ 30, 7 ], @user.reload.reminder_days
    assert boats(:alize).reload.reminders_enabled?
  end
end
