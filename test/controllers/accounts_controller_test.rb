require "test_helper"

class AccountsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "show sums up the email reminders and links to their settings" do
    get account_path
    assert_select "p", /30 et 7 jours avant une échéance/
    assert_select "a[href=?]", edit_reminder_settings_path, "Régler les rappels"

    users(:one).update!(reminders_enabled: false)
    get account_path
    assert_select "p", /Suspendus/
  end

  test "show requires a signed-in user" do
    sign_out
    get account_path
    assert_redirected_to new_session_path
  end

  test "show: preferences, exports, sign out and deletion" do
    get account_path

    assert_response :success
    assert_select "h1", "Compte"
    assert_select "input[type=radio][name='user[theme]']", 3
    assert_select "input[type=radio][name='user[theme]'][value=auto][checked]"
    assert_select "select[name='user[time_zone]'] option[selected][value='Europe/Paris']"
    assert_select "select[name='user[time_zone]'] optgroup[label='Fréquents'] option[value='America/Martinique']", /Martinique \(UTC−04:00\)/
    assert_select "a[href=?]", account_export_path("interventions", format: :csv), text: /Journal d'interventions/
    assert_select "a[href$='.csv']", 4
    assert_select "form[action=?] button", session_path, "Se déconnecter"
    assert_select "form[action=?][data-turbo-confirm] input[type=password][name=password]", account_path
    assert_select "p", /vos 2 bateaux/
  end

  test "the header keeps the account, the email reminders and the theme in the account menu" do
    get root_path
    assert_select ".app-header__nav > button[popovertarget=account-menu][aria-label=?]", "Compte et préférences"
    assert_select ".app-header__nav > a", 0
    assert_select ".app-header__nav > button[data-controller=theme]", 0
    assert_select ".app-header #account-menu[popover]" do
      assert_select "p", users(:one).email_address
      assert_select "a[href=?]", account_path, "Mon compte"
      assert_select "a[href=?]", edit_reminder_settings_path, "Rappels par e-mail"
      assert_select "button[role=switch][aria-checked=false][data-controller=theme][data-theme-url-value=?]", account_preferences_path, "Mode sombre"
      assert_select "form[action=?] button", session_path, "Se déconnecter"
    end
  end

  test "the account menu marks the current page and the dark theme" do
    users(:one).update!(theme: :dark)
    get edit_reminder_settings_path
    assert_select "#account-menu a[href=?][aria-current=page]", edit_reminder_settings_path
    assert_select "#account-menu a[href=?]:not([aria-current])", account_path
    assert_select "#account-menu button[role=switch][aria-checked=true]"
  end

  test "signed out, the header only offers the theme button" do
    sign_out
    get new_session_path
    assert_select ".app-header__nav > button[data-controller=theme][aria-label=?]", "Changer de thème"
    assert_select "#account-menu", 0
  end

  test "destroy with the wrong password keeps the account" do
    assert_no_difference -> { User.count } do
      delete account_path, params: { password: "mauvais" }
    end

    assert_response :unprocessable_entity
    assert_select "#delete-password[aria-invalid=true]"
    assert_select "#delete-password-error", /Mot de passe incorrect/
  end

  test "destroy with the password deletes the account and signs out" do
    user = users(:one)

    assert_difference -> { User.count }, -1 do
      delete account_path, params: { password: "password" }
    end

    assert_redirected_to new_registration_path
    assert_not User.exists?(user.id)
    assert cookies[:session_id].blank?
    follow_redirect!
    assert_select ".flash", /Compte supprimé/
  end
end
