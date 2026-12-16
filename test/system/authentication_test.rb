require "application_system_test_case"

class AuthenticationTest < ApplicationSystemTestCase
  test "signing up, signing out and signing back in" do
    visit root_path
    click_on "Créer un compte"

    fill_in "Adresse e-mail", with: "skipper@example.com"
    fill_in "Mot de passe", with: "motdepasse"
    fill_in "Confirmation du mot de passe", with: "motdepasse"
    click_on "Créer le compte"

    assert_text "Bienvenue à bord."
    open_account_menu
    click_on "Mon compte"
    assert_text "Connecté avec skipper@example.com."

    open_account_menu
    within("#account-menu") { click_on "Se déconnecter" }
    assert_selector "h1", text: "Connexion"

    fill_in "Adresse e-mail", with: "skipper@example.com"
    fill_in "Mot de passe", with: "motdepasse"
    click_on "Se connecter"

    assert_selector "h1", text: "Tableau de bord"
  end

  test "toggling the theme persists across pages" do
    visit new_session_path
    initial = page.evaluate_script("document.documentElement.dataset.theme")
    expected = initial == "dark" ? "light" : "dark"

    click_on "Changer de thème"
    assert_equal expected, page.evaluate_script("document.documentElement.dataset.theme")

    visit new_registration_path
    assert_equal expected, page.evaluate_script("document.documentElement.dataset.theme")
  end

  test "signed in, the switch of the account menu saves the account's theme" do
    sign_in users(:one)
    assert_no_button "Changer de thème"
    open_account_menu
    switch = find("#account-menu [role=switch]", text: "Mode sombre")
    was_dark = switch["aria-checked"] == "true"

    switch.click
    assert_selector "html[data-theme-preference]"
    expected = page.evaluate_script("document.documentElement.dataset.theme")
    assert_equal was_dark ? "light" : "dark", expected
    assert_equal (!was_dark).to_s, switch["aria-checked"]

    visit account_path
    assert_equal expected, users(:one).reload.theme
    assert_selector "html[data-theme=#{expected}]"
  end

  test "deleting the account" do
    sign_in users(:one)
    open_account_menu
    click_on "Mon compte"
    fill_in "Mot de passe, pour confirmer", with: "password"
    accept_confirm { click_on "Supprimer définitivement le compte" }

    assert_text "Compte supprimé"
    assert_selector "h1", text: "Créer un compte"
  end

  test "the account menu works from the keyboard" do
    sign_in users(:one)
    button = find("button[aria-label='Compte et préférences']")

    button.send_keys(:enter)
    assert_selector "#account-menu:popover-open"
    page.send_keys(:tab)
    assert_equal "Mon compte", page.evaluate_script("document.activeElement.textContent.trim()")
    page.send_keys(:tab)
    assert_equal "Rappels par e-mail", page.evaluate_script("document.activeElement.textContent.trim()")

    page.send_keys(:escape)
    assert_no_selector "#account-menu:popover-open"
    assert_equal "Compte et préférences", page.evaluate_script("document.activeElement.getAttribute('aria-label')")

    button.send_keys(:enter)
    page.send_keys(:tab, :tab, :enter)
    assert_selector "h1", text: "Rappels par e-mail"
  end

  private
    def open_account_menu
      click_on "Compte et préférences"
      assert_selector "#account-menu:popover-open"
    end

    def sign_in(user)
      visit new_session_path
      fill_in "Adresse e-mail", with: user.email_address
      fill_in "Mot de passe", with: "password"
      click_on "Se connecter"
      assert_selector "h1", text: "Tableau de bord"
    end
end
