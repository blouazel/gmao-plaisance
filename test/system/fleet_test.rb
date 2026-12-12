require "application_system_test_case"

class FleetTest < ApplicationSystemTestCase
  setup do
    visit new_session_path
    fill_in "Adresse e-mail", with: users(:two).email_address
    fill_in "Mot de passe", with: "password"
    click_on "Se connecter"
    assert_selector "h1", text: "Ma flotte"
  end

  test "creating a sailboat with two engines and recording their hours" do
    click_on "Ajouter un bateau"
    assert_selector "h1", text: "Nouveau bateau"
    puts "DEBUG before choose: #{page.evaluate_script("document.querySelectorAll('#boat_name').length")}"
    assert_checked_field "Voilier", visible: :all
    page.execute_script("window.__keys = []; document.addEventListener('keydown', e => window.__keys.push(e.key + '@' + e.target.id + ':' + e.defaultPrevented), true); document.addEventListener('beforeinput', e => window.__keys.push('bi:' + e.data), true)")
    fill_in "Nom", with: "Kraken"
    puts "DEBUG after Nom: #{page.evaluate_script("document.getElementById('boat_name').value").inspect} active=#{page.evaluate_script("document.activeElement.id")} keys=#{page.evaluate_script("window.__keys.join(' ')")} url=#{page.current_url} ua=#{page.evaluate_script("navigator.userAgent")}"
    fill_in "Constructeur", with: "Lagoon"
    puts "DEBUG after Constructeur: name=#{page.evaluate_script("document.getElementById('boat_name').value").inspect} builder=#{page.evaluate_script("document.getElementById('boat_builder').value").inspect}"
    assert_field "Nom", with: "Kraken"
    click_on "Créer le bateau"
    assert_text "Kraken est à flot."

    click_on "Ajouter un équipement"
    assert_selector "h1", text: "Nouvel équipement"
    fill_in "Nom", with: "Propulsion"
    click_on "Ajouter l'équipement"
    assert_text "Propulsion ajouté."

    { "Bâbord" => "Moteur bâbord", "Tribord" => "Moteur tribord" }.each do |side, display_name|
      click_on "Ajouter un équipement"
      assert_selector "h1", text: "Nouvel équipement"
      fill_in "Nom", with: "Moteur"
      select "Propulsion", from: "Rangé dans"
      fill_in "Marque", with: "Yanmar"
      fill_in "Modèle", with: "3YM20"
      check "Compteur d'heures"
      select side, from: "Position à bord"
      click_on "Ajouter l'équipement"
      assert_text "#{display_name} ajouté."
    end

    assert_selector ".gb-hours", count: 2

    within(".gb-hours", text: "Moteur bâbord") { click_on "Relever les heures" }
    fill_in "Heures", with: "412"
    click_on "Enregistrer le relevé"
    assert_text "Moteur bâbord : 412 h relevées."

    within(".gb-hours", text: "Moteur tribord") { click_on "Relever les heures" }
    fill_in "Heures", with: "398"
    click_on "Enregistrer le relevé"
    assert_selector ".gb-hours", text: /Moteur bâbord.*412 h/m
    assert_selector ".gb-hours", text: /Moteur tribord.*398 h/m

    within(".gb-hours", text: "Moteur bâbord") { click_on "Relever les heures" }
    assert_text "Dernier relevé : 412 h"
    fill_in "Heures", with: "400"
    click_on "Enregistrer le relevé"
    assert_text "Heures inférieures au relevé précédent (412 h"
  end
end
