require "test_helper"

class Account::PreferencesControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "update saves the theme and the time zone" do
    patch account_preferences_path, params: { user: { theme: "dark", time_zone: "America/Martinique" } }

    assert_redirected_to account_path
    users(:one).reload.then do |user|
      assert user.theme_dark?
      assert_equal "America/Martinique", user.time_zone
    end
  end

  test "update ignores other attributes" do
    patch account_preferences_path, params: { user: { theme: "light", email_address: "pirate@example.com" } }
    assert_equal "one@example.com", users(:one).reload.email_address
  end

  test "update with an unknown time zone re-renders the account page" do
    patch account_preferences_path, params: { user: { time_zone: "Mars/Olympus" } }

    assert_response :unprocessable_entity
    assert_select ".form-errors", /Fuseau horaire/
    assert_equal "Europe/Paris", users(:one).reload.time_zone
  end

  test "update from the theme button answers in JSON" do
    patch account_preferences_path, params: { user: { theme: "dark" } }, as: :json

    assert_response :no_content
    assert users(:one).reload.theme_dark?
  end

  test "the page is rendered with the account's theme" do
    users(:one).update!(theme: :dark)
    get root_path
    assert_select "html[data-theme=dark][data-theme-preference=dark]"

    users(:one).update!(theme: :auto)
    get root_path
    assert_select "html[data-theme-preference=auto]"
  end

  test "signed out, the theme is left to the device" do
    sign_out
    get new_session_path
    assert_select "html[data-theme-preference]", 0
  end
end
