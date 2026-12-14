require "application_system_test_case"

class JournalTest < ApplicationSystemTestCase
  setup do
    visit new_session_path
    fill_in "Adresse e-mail", with: users(:one).email_address
    fill_in "Mot de passe", with: "password"
    click_on "Se connecter"
    assert_selector "h1", text: "Tableau de bord"
  end

  test "recording an intervention that closes a task from the + Intervention button" do
    click_on "Intervention"
    click_on "Alizé"
    assert_selector "h1", text: "Enregistrer une intervention"

    select "Vidange huile moteur", from: "Tâche close par cette intervention"
    assert_no_select "Équipement" # the task's
    assert_field "Opération", with: "Vidange huile moteur"
    fill_in "Heures relevées", with: "1260"
    choose "Un professionnel", allow_label_click: true
    fill_in "Nom du professionnel", with: "Chantier du port"
    fill_in "Main d'œuvre", with: "95,50"
    attach_file "Factures", file_fixture("invoice.pdf")
    click_on "Enregistrer l'intervention"

    assert_text "Vidange huile moteur : fait. Prochaine échéance :"
    assert_text "Chantier du port (professionnel)"
    assert_text "95,50"
    assert_text "invoice.pdf"

    click_on "Voir le journal"
    assert_selector ".gb-entry", text: "Vidange huile moteur"
  end

  test "closing a task proposes the plan's parts and takes them out of the stock" do
    within(".boat-list") { click_on "Alizé" }
    assert_selector "h1", text: "Alizé" # else "Intervention" may hit the dashboard's button, which asks for the boat
    click_on "Intervention"

    assert_no_field "Huile 15W40" # no task chosen yet
    select "Vidange huile moteur", from: "Tâche close par cette intervention"
    assert_field "Filtre à huile", with: "1"
    assert_field "Huile 15W40", with: "5.5"
    fill_in "Huile 15W40", with: "3"
    fill_in "Heures relevées", with: "1260"
    select "Turbine Jabsco (1 pièce)", from: "Autre pièce"
    fill_in "Quantité", with: "1"
    click_on "Enregistrer l'intervention"

    assert_text "Vidange huile moteur : fait."
    within("section", text: "Pièces utilisées") do
      assert_selector ".parts__row", count: 3
    end

    click_on "Huile 15W40"
    assert_selector ".stock-card__value", text: "0"
    assert_selector ".gb-pill--danger", text: "Épuisé"
  end

  test "reporting a fault, then repairing it" do
    within(".boat-list") { click_on "Alizé" }
    assert_selector "h1", text: "Alizé" # else "Intervention" may hit the dashboard's button, which asks for the boat
    click_on "Signaler une panne"
    select "Propulsion", from: "Équipement"
    select "Moteur bâbord", from: "Sous-équipement"
    select "Turbine", from: "maintenance_task_equipment_id_2"
    fill_in "Panne", with: "Débit d'eau faible"
    choose "Haute", allow_label_click: true
    attach_file "Photo", file_fixture("photo.jpg")
    click_on "Signaler la panne"
    assert_text "Panne signalée : Débit d'eau faible."

    click_on "Marquer comme réparé"
    fill_in "Notes", with: "Turbine changée"
    click_on "Enregistrer l'intervention"
    assert_text "Débit d'eau faible : fait."

    click_on "Panne : Débit d'eau faible"
    assert_selector ".gb-pill--success", text: "Fait"
  end

  test "the fault's equipment is chosen level by level, and can stay at an intermediate level" do
    within(".boat-list") { click_on "Alizé" }
    assert_selector "h1", text: "Alizé"
    click_on "Signaler une panne"
    assert_no_field "Sous-équipement"
    assert_no_selector "option", text: "Moteur bâbord" # only the top level at first

    select "Propulsion", from: "Équipement"
    assert_equal [ "Aucun en particulier", "Moteur bâbord", "Moteur tribord" ],
      find_field("Sous-équipement").all("option").map(&:text) # the children of Propulsion only
    select "Moteur tribord", from: "Sous-équipement"
    assert_no_field "maintenance_task_equipment_id_2" # the starboard engine has no sub-equipment
    select "Moteur bâbord", from: "Sous-équipement"
    assert_field "maintenance_task_equipment_id_2", with: ""
    assert_equal [ "Aucun en particulier", "Turbine" ], find_field("maintenance_task_equipment_id_2").all("option").map(&:text)

    select "Gréement", from: "Équipement"
    assert_no_field "Sous-équipement" # changing a level drops the lists below it

    select "Propulsion", from: "Équipement"
    select "Moteur bâbord", from: "Sous-équipement"
    fill_in "Panne", with: "Fumée noire"
    click_on "Signaler la panne"
    assert_text "Panne signalée : Fumée noire."
    within(".breadcrumb") { assert_link "Moteur bâbord" } # the intermediate level, kept
  end

  test "a free intervention's equipment is chosen level by level, hidden while a task is chosen" do
    visit new_boat_intervention_path(boats(:alize))
    assert_selector "h1", text: "Enregistrer une intervention"

    select "Propulsion", from: "Équipement"
    assert_equal [ "Aucun en particulier", "Moteur bâbord", "Moteur tribord" ], find_field("Sous-équipement").all("option").map(&:text)
    select "Moteur tribord", from: "Sous-équipement"
    select "Vidange huile moteur", from: "Tâche close par cette intervention"
    assert_no_select "Équipement" # the task's
    select "Aucune : intervention libre", from: "Tâche close par cette intervention"
    assert_select "Sous-équipement", selected: "Moteur tribord" # kept while hidden

    fill_in "Opération", with: "Contrôle de l'alternateur"
    click_on "Enregistrer l'intervention"
    assert_selector "h1", text: "Contrôle de l'alternateur"
    assert_text "Moteur tribord"
  end
end
