require "application_system_test_case"

class MaintenanceTest < ApplicationSystemTestCase
  setup do
    visit new_session_path
    fill_in "Adresse e-mail", with: users(:one).email_address
    fill_in "Mot de passe", with: "password"
    click_on "Se connecter"
    assert_selector "h1", text: "Tableau de bord"
  end

  test "planning an oil change, seeing it due, marking it done" do
    within(".boat-list") { click_on "Alizé" }
    within(".tree", match: :first) { all(".tree__item", text: "Moteur").last.click } # port, then starboard
    assert_selector "h1", text: "Moteur tribord"

    click_on "Ajouter un plan"
    fill_in "Opération", with: "Vidange tribord"
    fill_in "Tous les", with: "12"
    select "mois", from: "Unité"
    fill_in "Toutes les (heures)", with: "200"
    fill_in "Heures à la dernière intervention", with: "900"
    click_on "Créer le plan"
    assert_text "Plan « Vidange tribord » créé."
    assert_selector ".gb-task .gb-pill--danger", text: "En retard"

    select "Filtre à huile (2 pièces)", from: "Pièce"
    assert_no_field "Nom de la nouvelle pièce"
    fill_in "Quantité", with: "1"
    click_on "Ajouter la pièce"
    assert_text "Pièce ajoutée : Filtre à huile."

    fill_in "Nom de la nouvelle pièce", with: "Joint de bouchon"
    fill_in "Quantité", with: "1"
    click_on "Ajouter la pièce"
    assert_text "Pièce ajoutée : Joint de bouchon."

    visit root_path
    within("#overdue") { click_on "Vidange tribord" }
    click_on "Marquer comme fait"
    assert_select "Opération", selected: "Vidange tribord"
    assert_field "Intitulé", with: "Vidange tribord" # proposed from the task, can be changed
    assert_field "Filtre à huile", with: "1"
    fill_in "Heures relevées", with: "1185"
    click_on "Enregistrer l'intervention"

    assert_text "Vidange tribord : fait. Prochaine échéance :"
    assert_selector "h1", text: "Vidange tribord"
    visit root_path
    within("#upcoming") { assert_text "Vidange tribord" }
  end
end
