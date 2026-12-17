require "application_system_test_case"

class FleetTest < ApplicationSystemTestCase
  setup do
    visit new_session_path
    fill_in "Adresse e-mail", with: users(:two).email_address
    fill_in "Mot de passe", with: "password"
    click_on "Se connecter"
    assert_selector "h1", text: "Tableau de bord"
  end

  test "creating a sailboat with two engines and recording their hours" do
    click_on "Ajouter un bateau"
    choose "boat_kind_sailboat", allow_label_click: true
    fill_in "Nom", with: "Kraken"
    fill_in "Constructeur", with: "Lagoon"
    choose "Aucun", allow_label_click: true
    click_on "Créer le bateau"
    assert_text "Kraken est à flot."

    click_on "Ajouter un équipement"
    fill_in "Nom", with: "Propulsion"
    click_on "Ajouter l'équipement"
    assert_text "Propulsion ajouté."

    { "Bâbord" => "Moteur bâbord", "Tribord" => "Moteur tribord" }.each do |side, display_name|
      click_on "Ajouter un équipement"
      fill_in "Nom", with: "Moteur"
      select "Propulsion", from: "Équipement parent"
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

  test "creating a motorboat from its template, two engines, without some items" do
    click_on "Ajouter un bateau"
    choose "boat_kind_motorboat", allow_label_click: true
    fill_in "Nom", with: "Goélette"

    # The template follows the kind; systems open folded.
    assert_checked_field "Bateau à moteur", visible: :all, id: /outfitting_boat_model_id/
    within(".outfit:not([hidden])") do
      assert_selector "label", text: "Propulsion"
      assert_no_selector "label", text: "Moteur"
    end
    choose "2 moteurs", allow_label_click: true
    click_on "Afficher le détail : Propulsion"
    within(".outfit:not([hidden])") do
      assert_selector "button", text: "1/1"
      uncheck "Moteur", allow_label_click: true
      assert_selector "button", text: "0/1"
      check "Moteur", allow_label_click: true
      assert_selector "button", text: "1/1"
      uncheck "Propulsion", allow_label_click: true
      assert_no_checked_field "Moteur", visible: :all
      check "Moteur", allow_label_click: true
      assert_checked_field "Propulsion", visible: :all
    end
    click_on "Créer le bateau"
    assert_text "Goélette est à flot."

    assert_selector ".gb-hours", count: 2
    assert_selector ".tree__name", text: "Moteur bâbord"
    assert_selector ".tree__name", text: "Moteur tribord"
  end

  test "typing a make and model of the catalog offers its manufacturer plan" do
    visit new_boat_equipment_path(boats(:other_users_boat))
    fill_in "Nom", with: "Moteur"
    fill_in "Marque", with: "y"
    assert_selector ".autocomplete__rest", text: "anmar"
    find_field("Marque").send_keys(:tab)
    assert_field "Marque", with: "Yanmar"

    fill_in "Modèle", with: "3YM99"
    assert_no_field "Appliquer le plan d'entretien constructeur du Yanmar 3YM30"

    fill_in "Modèle", with: "3y"
    find(".autocomplete__rest", text: "M30").click
    assert_field "Modèle", with: "3YM30"
    assert_field "Appliquer le plan d'entretien constructeur du Yanmar 3YM30", checked: true
    click_on "Ajouter l'équipement"

    assert_text "Moteur ajouté avec 3 opérations d'entretien du constructeur."
    assert_text "Remplacement du filtre à huile"
  end

  test "on a computer screen, the equipment tree sits on the left of the page" do
    page.current_window.resize_to(1280, 800)
    mistral = boats(:other_users_boat)
    mistral.equipment.create!(name: "Turbine", parent: equipment(:mistral_engine))
    visit boat_path(mistral)

    within ".app-sidebar" do
      assert_selector ".sidebar__boat[aria-current=page]", text: "Mistral"
      assert_no_link "Turbine"
      click_on "Sous-équipements de Moteur"
      click_on "Turbine"
    end
    assert_selector "h1", text: "Turbine"
    assert_selector ".app-sidebar a[aria-current=page]", text: "Turbine"
    within(".app-sidebar") { click_on "Moteur" }
    assert_selector "h1", text: "Moteur"
    # The tree's frame is centred in the sidebar; the page body has the same margin on both sides.
    sidebar, tree, main = [ ".app-sidebar", ".sidebar > .tree", ".app-main > .page-head" ].map { |selector| evaluate_script("document.querySelector('#{selector}').getBoundingClientRect().toJSON()") }
    width = evaluate_script("document.documentElement.clientWidth")
    assert_in_delta 0, sidebar["left"], 1
    assert_in_delta tree["left"] - sidebar["left"], sidebar["right"] - tree["right"], 2
    assert_in_delta main["left"] - sidebar["right"], width - main["right"], 2
    # The header follows the same margins: brand over the tree's frame, account button over the body's right edge.
    brand, nav = [ ".app-header__brand", ".app-header__nav" ].map { |selector| evaluate_script("document.querySelector('#{selector}').getBoundingClientRect().toJSON()") }
    assert_in_delta tree["left"], brand["left"], 1
    assert_in_delta main["right"], nav["right"], 1

    # The dashboard's header keeps the same 32 px margins.
    visit root_path
    brand, nav = [ ".app-header__brand", ".app-header__nav" ].map { |selector| evaluate_script("document.querySelector('#{selector}').getBoundingClientRect().toJSON()") }
    assert_in_delta 32, brand["left"], 1
    assert_in_delta evaluate_script("document.documentElement.clientWidth") - 32, nav["right"], 1

    visit boat_equipment_path(mistral, equipment(:mistral_engine))
    page.current_window.resize_to(390, 844)
    assert_no_selector ".app-sidebar"
    assert_selector "h1", text: "Moteur"
  ensure
    page.current_window.resize_to(390, 844)
  end

  test "on a computer screen, the equipment column is resized by dragging its edge, and keeps its width" do
    page.current_window.resize_to(1280, 800)
    visit boat_path(boats(:other_users_boat))
    handle = find(".app-sidebar__resizer")
    assert_equal "304", handle["aria-valuenow"]
    assert_in_delta 304, rect(".app-sidebar")["width"], 1

    page.driver.browser.action.drag_and_drop_by(handle.native, 96, 0).perform
    assert_in_delta 400, rect(".app-sidebar")["width"], 2
    assert_in_delta 400, handle["aria-valuenow"].to_i, 2
    # The tree's frame keeps 32 px on each side, the logo stays over its left edge.
    assert_in_delta 400 - 64, rect(".sidebar > .tree")["width"], 2
    assert_in_delta rect(".sidebar > .tree")["left"], rect(".gb-logo")["left"], 1

    visit boat_equipment_path(boats(:other_users_boat), equipment(:mistral_engine))
    assert_in_delta 400, rect(".app-sidebar")["width"], 2

    find(".app-sidebar__resizer").send_keys(:arrow_left)
    assert_in_delta 384, rect(".app-sidebar")["width"], 2
    find(".app-sidebar__resizer").send_keys(:home)
    assert_in_delta 240, rect(".app-sidebar")["width"], 1

    find(".app-sidebar__resizer").double_click
    assert_in_delta 304, rect(".app-sidebar")["width"], 1
  ensure
    page.current_window.resize_to(390, 844)
  end

  test "on a computer screen, the delete zone of a form is as wide as the form" do
    page.current_window.resize_to(1440, 900)
    visit edit_boat_equipment_path(boats(:other_users_boat), equipment(:mistral_engine))

    form, zone = rect(".app-main > .card"), rect(".danger-zone")
    assert_operator form["width"], :<, rect(".app-main")["width"] - 64
    assert_in_delta form["left"], zone["left"], 1
    assert_in_delta form["width"], zone["width"], 1
    assert_in_delta form["width"], rect(".danger-zone .gb-btn")["width"], 1
  ensure
    page.current_window.resize_to(390, 844)
  end

  private
    def rect(selector)
      evaluate_script("document.querySelector('#{selector}').getBoundingClientRect().toJSON()")
    end
end
