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

    select "Propulsion", from: "Équipement"
    select "Moteur bâbord", from: "Sous-équipement"
    select "Vidange huile moteur", from: "Opération"
    assert_field "Intitulé", with: "Vidange huile moteur"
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
    select "Propulsion", from: "Équipement"
    select "Moteur bâbord", from: "Sous-équipement"
    select "Vidange huile moteur", from: "Opération"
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

  test "a new intervention starts from the equipment: its planned operations, those of its parents, or another one" do
    visit new_boat_intervention_path(boats(:alize))
    assert_selector "h1", text: "Enregistrer une intervention"
    assert_no_select "Opération" # no equipment chosen yet

    select "Propulsion", from: "Équipement"
    assert_no_select "Opération" # nothing planned on Propulsion itself
    select "Moteur bâbord", from: "Sous-équipement"
    assert_equal [ "Vidange huile moteur", "Hivernage moteur", "Autre (non prévue)" ], find_field("Opération").all("option").map(&:text)
    assert_select "Opération", selected: "Autre (non prévue)"
    select "Vidange huile moteur", from: "Opération"
    assert_field "Intitulé", with: "Vidange huile moteur"
    assert_field "Huile 15W40", with: "5.5" # the plan's parts

    select "Turbine", from: "intervention_equipment_id_2"
    assert_equal [ "Vidange huile moteur · Moteur bâbord", "Hivernage moteur · Moteur bâbord", "Autre (non prévue)" ],
      find_field("Opération").all("option").map(&:text) # the engine's tasks, named after it
    assert_select "Opération", selected: "Vidange huile moteur · Moteur bâbord" # kept

    select "Gréement", from: "Équipement"
    assert_equal [ "Contrôle gréement dormant", "Autre (non prévue)" ], find_field("Opération").all("option").map(&:text)
    assert_select "Opération", selected: "Autre (non prévue)" # the engine's task is dropped, and its title
    assert_field "Intitulé", with: ""
    assert_no_field "Huile 15W40"

    fill_in "Intitulé", with: "Contrôle des ridoirs"
    click_on "Enregistrer l'intervention"
    assert_selector "h1", text: "Contrôle des ridoirs"
    assert_text "Gréement"
    assert maintenance_tasks(:rigging_check).reload.open?
  end

  test "from a task, the equipment and the operation are filled in" do
    visit new_boat_intervention_path(boats(:alize), maintenance_task_id: maintenance_tasks(:oil_change).id)

    assert_select "Équipement", selected: "Propulsion"
    assert_select "Sous-équipement", selected: "Moteur bâbord"
    assert_select "Opération", selected: "Vidange huile moteur"
    assert_field "Intitulé", with: "Vidange huile moteur"
  end

  test "the labor field shows only for an intervention done by a professional" do
    visit new_boat_intervention_path(boats(:alize), equipment_id: equipment(:rigging).id)

    assert_checked_field "Moi", visible: :all
    assert_no_field "Main d'œuvre"
    choose "Un professionnel", allow_label_click: true
    assert_field "Main d'œuvre"
    fill_in "Main d'œuvre", with: "120"
    choose "Moi", allow_label_click: true
    assert_no_field "Main d'œuvre"
    fill_in "Intitulé", with: "Changement des ridoirs"
    click_on "Enregistrer l'intervention"

    assert_selector "h1", text: "Changement des ridoirs"
    assert_no_text "Main d'œuvre"
    assert_nil Intervention.find_by!(title: "Changement des ridoirs").labor_cost_cents
  end

  test "replacing an equipment by myself: the price of the new unit, no labor" do
    visit new_boat_equipment_replacement_path(boats(:alize), equipment(:port_engine))

    assert_field "Prix de l'équipement"
    assert_no_field "Main d'œuvre"
    choose "Un professionnel", allow_label_click: true
    assert_field "Prix de l'équipement"
    assert_field "Main d'œuvre"
  end
end
