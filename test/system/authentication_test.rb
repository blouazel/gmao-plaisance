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
    assert_text "Connecté en tant que skipper@example.com."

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
end
