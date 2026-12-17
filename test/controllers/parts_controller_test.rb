require "test_helper"

class PartsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    travel_to Date.new(2026, 12, 12)
  end

  test "index: what to buy, then every part by stock" do
    get parts_path

    assert_response :success
    assert_select "h1", "Stock de pièces"
    assert_select "#to-buy-title", "À commander"
    assert_select "#to-buy .gb-part", 1
    assert_select "#to-buy .gb-task__title", "Huile 15W40"
    assert_select "#to-buy .gb-task__note", /Manque 2,5.L pour Vidange huile moteur \(Alizé\) · seuil 5.L/
    assert_equal [ "Stock commun", "Alizé", "Goéland" ], css_select("#all .group-head").map(&:text)
    assert_select "#all .gb-part", 4
    assert_select ".gb-task__title", { text: "Huile 10W30", count: 0 }
  end

  test "index for a boat: the common stock and that boat's parts" do
    get parts_path(boat_id: boats(:alize).id)

    assert_select "#all .gb-part", 3
    assert_select ".gb-task__title", { text: "Anode d'arbre", count: 0 }
  end

  test "show: stock, details, plans and movements" do
    get part_path(parts(:oil))

    assert_response :success
    assert_select ".stock-card__value", "3 L"
    assert_select ".stock-card .gb-pill--warning", /Sous le seuil/
    assert_select ".stock-card", /Manque 2,5.L/
    assert_select ".details dd", "9,50 €"
    assert_select ".parts__row", /Vidange huile moteur/
    assert_select ".parts__row .data", "−5,5 L"
    assert_select ".parts__row a[href='#{boat_intervention_path(boats(:alize), interventions(:oil_change_last_year))}']"
    assert_select ".parts__row", /Réception/
    assert_select ".parts__row .data", "+8,5 L"
  end

  test "create with an initial quantity" do
    assert_difference -> { users(:one).parts.count } => 1, -> { StockMovement.count } => 1 do
      post parts_path, params: { part: { name: "Anode de safran", unit: "piece", boat_id: boats(:alize).id, location: "À bord",
        unit_price: "12,50", initial_quantity: "2", reorder_threshold: "1" } }
    end

    part = users(:one).parts.find_by!(name: "Anode de safran")
    assert_redirected_to part_path(part)
    assert_equal [ boats(:alize), 2, 1250 ], [ part.boat, part.quantity_on_hand, part.unit_price_cents ]
  end

  test "the quantity fields follow the unit: whole pieces, liters to the hundredth" do
    get new_part_path
    assert_select "form[data-controller=quantity-unit]"
    assert_select "select[name='part[unit]'][data-quantity-unit-target=unit]"
    assert_select "input[name='part[reorder_threshold]'][step='1'][inputmode=numeric]"
    assert_select "input[name='part[initial_quantity]'][step='1']"

    get edit_part_path(parts(:oil))
    assert_select "input[name='part[reorder_threshold]'][step='0.01'][value='5']"
  end

  test "create with errors" do
    post parts_path, params: { part: { name: "Filtre à huile" } }

    assert_response :unprocessable_entity
    assert_select ".form-errors", /existe déjà/
  end

  test "a boat of another account is out of reach" do
    post parts_path, params: { part: { name: "Hélice", boat_id: boats(:other_users_boat).id } }
    assert_response :not_found
  end

  test "update does not touch the stock" do
    patch part_path(parts(:oil_filter)), params: { part: { name: "Filtre à huile Yanmar", initial_quantity: "10", reorder_threshold: "2" } }

    assert_redirected_to part_path(parts(:oil_filter))
    assert_equal [ "Filtre à huile Yanmar", 2, 2 ], parts(:oil_filter).reload.then { |part| [ part.name, part.quantity_on_hand, part.reorder_threshold ] }
  end

  test "the manufacturer is entered with suggestions and shown on the part" do
    parts(:oil).update!(manufacturer: "Motul")
    get new_part_path
    assert_select "input[name='part[manufacturer]'][list=part-manufacturers]"
    assert_select "#part-manufacturers option", count: 2 # Yanmar on the oil filter and the engines, once; Motul
    assert_select "#part-manufacturers option[value=Motul] + option[value=Yanmar]"

    patch part_path(parts(:impeller)), params: { part: { manufacturer: "Jabsco" } }
    follow_redirect!

    assert_select ".details dd", "Jabsco"
  end

  test "manufacturer suggestions come only from the account's own parts and equipment" do
    users(:two).parts.create!(name: "Courroie", manufacturer: "Volvo Penta")
    boats(:other_users_boat).equipment.create!(name: "Moteur", brand: "Nanni")
    get new_part_path

    assert_select "#part-manufacturers option[value='Volvo Penta']", count: 0
    assert_select "#part-manufacturers option[value=Nanni]", count: 0
  end

  test "the supplier link opens the supplier's page in a new tab" do
    get edit_part_path(parts(:oil_filter))
    assert_select "input[inputmode=url][name='part[supplier_url]']"

    patch part_path(parts(:oil_filter)), params: { part: { supplier_url: "www.uship.fr/filtre-yanmar" } }
    follow_redirect!

    assert_select ".details a[href='https://www.uship.fr/filtre-yanmar'][target=_blank][rel~=noopener]", "www.uship.fr"
  end

  test "no supplier link, no line" do
    get part_path(parts(:oil_filter))

    assert_select ".details dt", { text: "Lien fournisseur", count: 0 }
  end

  test "destroy an unused part" do
    assert_difference -> { Part.count }, -1 do
      delete part_path(parts(:impeller))
    end
    assert_redirected_to parts_path
  end

  test "a used part stays" do
    assert_no_difference -> { Part.count } do
      delete part_path(parts(:oil))
    end
    assert_redirected_to edit_part_path(parts(:oil))
    assert_match(/utilisée par des interventions/, flash[:alert])
  end

  test "parts of another account are out of reach" do
    get part_path(parts(:mistral_oil))
    assert_response :not_found

    delete part_path(parts(:mistral_oil))
    assert_response :not_found
  end
end
