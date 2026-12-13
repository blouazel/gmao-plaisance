require "test_helper"

class Boats::EquipmentControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @boat = boats(:alize)
  end

  test "new preselects the parent given in the URL" do
    get new_boat_equipment_path(@boat, parent_id: equipment(:propulsion).id)

    assert_response :success
    assert_select "select[name='equipment[parent_id]'] option[selected][value='#{equipment(:propulsion).id}']"
  end

  test "create an engine under Propulsion" do
    assert_difference -> { @boat.equipment.count } do
      post boat_equipment_index_path(@boat), params: { equipment: {
        name: "Moteur", parent_id: equipment(:propulsion).id, brand: "Volvo Penta", model_ref: "D2-40",
        tracks_hours: "1", side: "center", installed_on: "2020-05-01", category: "propulsion"
      } }
    end

    engine = @boat.equipment.reorder(:id).last
    assert_redirected_to boat_path(@boat)
    assert_equal equipment(:propulsion), engine.parent
    assert engine.tracks_hours?
    assert engine.center?
    assert engine.category_propulsion?
  end

  test "the form offers the 13 categories" do
    get new_boat_equipment_path(@boat)

    assert_select "select[name='equipment[category]'] option", 14 # blank + 13
    assert_select "select[name='equipment[category]'] option[value=standing_rigging]", "Gréement dormant"
  end

  test "create with errors" do
    post boat_equipment_index_path(@boat), params: { equipment: { name: "" } }
    assert_response :unprocessable_entity
  end

  test "a parent from another boat is not found" do
    assert_no_difference -> { Equipment.count } do
      post boat_equipment_index_path(@boat), params: { equipment: { name: "Turbine", parent_id: equipment(:mistral_engine).id } }
    end
    assert_response :not_found
  end

  test "show" do
    get boat_equipment_path(@boat, equipment(:port_engine))

    assert_response :success
    assert_select "h1", "Moteur bâbord"
    assert_select ".details dd", "Propulsion"
    assert_select ".readings__row", 2
    assert_select ".tree__name", "Turbine"
  end

  test "edit excludes the item and its descendants from parents" do
    get edit_boat_equipment_path(@boat, equipment(:propulsion))

    assert_response :success
    assert_select "select[name='equipment[parent_id]'] option", count: 2 # blank + Gréement
  end

  test "update" do
    patch boat_equipment_path(@boat, equipment(:impeller)), params: { equipment: { parent_id: equipment(:starboard_engine).id } }

    assert_redirected_to boat_equipment_path(@boat, equipment(:impeller))
    assert_equal equipment(:starboard_engine), equipment(:impeller).reload.parent
  end

  test "update refuses a cycle" do
    patch boat_equipment_path(@boat, equipment(:propulsion)), params: { equipment: { parent_id: equipment(:impeller).id } }
    assert_response :unprocessable_entity
  end

  test "destroy" do
    assert_difference -> { Equipment.count }, -2 do
      delete boat_equipment_path(@boat, equipment(:port_engine))
    end
    assert_redirected_to boat_path(@boat)
  end

  test "equipment of another boat or account is not found" do
    get boat_equipment_path(@boat, equipment(:outboard))
    assert_response :not_found

    get boat_equipment_path(boats(:other_users_boat), equipment(:mistral_engine))
    assert_response :not_found

    post boat_equipment_index_path(boats(:other_users_boat)), params: { equipment: { name: "Intrus" } }
    assert_response :not_found
  end

  test "documents are added to the existing ones and listed" do
    engine = equipment(:port_engine)
    engine.documents.attach(fixture_file_upload("invoice.pdf", "application/pdf"))

    patch boat_equipment_path(@boat, engine), params: { equipment: { name: "Moteur", documents: [ fixture_file_upload("photo.jpg", "image/jpeg") ] } }
    assert_equal %w[ invoice.pdf photo.jpg ], engine.reload.documents.map { it.filename.to_s }.sort

    get boat_equipment_path(@boat, engine)
    assert_select ".file-list__name", 2

    get edit_boat_equipment_path(@boat, engine)
    assert_select "button[aria-label='Retirer invoice.pdf']"
  end

  test "show: the history includes the sub-equipment" do
    get boat_equipment_path(@boat, equipment(:port_engine))

    assert_select "#history-title ~ .task-list .gb-entry__title", "Remplacement de la turbine"
    assert_select "#history-title ~ .task-list .gb-entry", 2
    assert_select ".fab-dock a[href=?]", new_boat_intervention_path(@boat, equipment_id: equipment(:port_engine).id)
  end

  test "the new form offers the engines and propellers of the catalog by brand" do
    get new_boat_equipment_path(@boat)

    assert_select "select[name='equipment[catalog_product_id]'] optgroup[label='Yanmar · moteurs'] option", "Yanmar 3YM30 · 29\u00A0ch · in-bord"
    assert_select "select[name='equipment[catalog_product_id]'] optgroup[label='Max-Prop · hélices'] option", "Max-Prop Easy"
  end

  test "create an engine from the catalog copies its manufacturer plans" do
    assert_difference -> { MaintenancePlan.count }, 3 do
      post boat_equipment_index_path(@boat), params: { equipment: {
        name: "", parent_id: equipment(:propulsion).id, catalog_product_id: catalog_products(:yanmar_3ym30).id
      } }
    end

    engine = @boat.equipment.reorder(:id).last
    assert_redirected_to boat_equipment_path(@boat, engine)
    assert_equal "Moteur ajouté avec 3 opérations d'entretien du constructeur.", flash[:notice]
    assert_equal "Yanmar 3YM30", engine.make_and_model
  end
end
