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
    click_on "Compte et préférences"
    assert_text "Connecté avec skipper@example.com."

    click_on "Se déconnecter"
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

  test "signed in, the theme button saves the account's theme" do
    sign_in users(:one)
    click_on "Changer de thème"
    assert_selector "html[data-theme-preference]"
    expected = page.evaluate_script("document.documentElement.dataset.theme")

    visit account_path
    assert_equal expected, users(:one).reload.theme
    assert_selector "html[data-theme=#{expected}]"
  end

  test "deleting the account" do
    sign_in users(:one)
    click_on "Compte et préférences"
    fill_in "Mot de passe, pour confirmer", with: "password"
    accept_confirm { click_on "Supprimer définitivement le compte" }

    assert_text "Compte supprimé"
    assert_selector "h1", text: "Créer un compte"
  end

  private
    def sign_in(user)
      visit new_session_path
      fill_in "Adresse e-mail", with: user.email_address
      fill_in "Mot de passe", with: "password"
      click_on "Se connecter"
      assert_selector "h1", text: "Tableau de bord"
    end
end
