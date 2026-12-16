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

  test "the form offers the 14 categories" do
    get new_boat_equipment_path(@boat)

    assert_select "select[name='equipment[category]'] option", 15 # blank + 14
    assert_select "select[name='equipment[category]'] option[value=standing_rigging]", "Gréement dormant"
    assert_select "select[name='equipment[category]'] option[value=running_rigging] + option[value=deck_hardware]", "Accastillage"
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

  test "the form suggests the makes and models of the catalog" do
    get new_boat_equipment_path(@boat)

    assert_select ".autocomplete input[name='equipment[brand]'][data-catalog-match-target=brand]"
    assert_select ".autocomplete input[name='equipment[model_ref]'][data-catalog-match-target=model]"
    products = JSON.parse(css_select("[data-controller=catalog-match]").first["data-catalog-match-products-value"])
    assert_includes products, { "brand" => "Volvo Penta", "model" => "D2-40", "name" => "Volvo Penta D2-40", "plans" => 1 }
    assert_includes products.map { it["brand"] }, "Max-Prop"
    assert_select ".catalog-offer[hidden] input[name='equipment[apply_catalog_plan]'][disabled]"
  end

  test "create an engine of a make and model of the catalog applies its manufacturer plans" do
    assert_difference -> { MaintenancePlan.count }, 3 do
      post boat_equipment_index_path(@boat), params: { equipment: {
        name: "Moteur", parent_id: equipment(:propulsion).id, brand: " yanmar ", model_ref: "3ym30", apply_catalog_plan: "1"
      } }
    end

    engine = @boat.equipment.reorder(:id).last
    assert_redirected_to boat_equipment_path(@boat, engine)
    assert_equal "Moteur ajouté avec 3 opérations d'entretien du constructeur.", flash[:notice]
    assert_equal "Yanmar 3YM30", engine.make_and_model
    assert_equal catalog_products(:yanmar_3ym30), engine.catalog_product
  end

  test "the plan is not applied when unchecked, nor for a make and model out of the catalog" do
    assert_no_difference -> { MaintenancePlan.count } do
      post boat_equipment_index_path(@boat), params: { equipment: { name: "Moteur", brand: "Yanmar", model_ref: "3YM30", apply_catalog_plan: "0" } }
      post boat_equipment_index_path(@boat), params: { equipment: { name: "Moteur", brand: "Beta Marine", model_ref: "25", apply_catalog_plan: "1" } }
    end

    assert_equal "Beta Marine 25", @boat.equipment.reorder(:id).last.make_and_model
    assert_nil @boat.equipment.reorder(:id).last.catalog_product
  end

  test "the form offers the plan when the make and model are already those of the catalog" do
    get edit_boat_equipment_path(@boat, equipment(:port_engine))

    assert_select ".catalog-offer:not([hidden]) label", "Appliquer le plan d'entretien constructeur du Yanmar 3YM30"
    assert_select ".catalog-offer input[name='equipment[apply_catalog_plan]'][checked]:not([disabled])"
  end

  test "editing an engine into a model of the catalog applies its plans once" do
    engine = equipment(:starboard_engine)

    assert_difference -> { engine.maintenance_plans.count }, 3 do
      patch boat_equipment_path(@boat, engine), params: { equipment: { model_ref: "3YM30", apply_catalog_plan: "1" } }
    end
    assert_equal "Équipement enregistré, avec 3 opérations d'entretien du Yanmar 3YM30.", flash[:notice]

    assert_no_difference -> { engine.maintenance_plans.count } do
      patch boat_equipment_path(@boat, engine), params: { equipment: { name: "Moteur", apply_catalog_plan: "1" } }
    end
    get edit_boat_equipment_path(@boat, engine)
    assert_select ".catalog-offer", 0
  end

  test "the sidebar marks the equipment shown as the current page" do
    get boat_equipment_path(@boat, equipment(:impeller))

    assert_select ".app-sidebar" do
      assert_select ".tree__item[aria-current=page]", 1
      assert_select ".tree__item[aria-current=page][href=?]", boat_equipment_path(@boat, equipment(:impeller)), text: "Turbine"
      assert_select ".sidebar__boat[aria-current]", 0
      assert_select ".tree__name", text: "Gréement"
      # The branches leading to it are unfolded.
      assert_select "button.sidebar__toggle[aria-expanded=true]", 2
      assert_select "div[hidden] .tree__name", text: "Turbine", count: 0
    end
  end

  test "the sidebar of a new sub-item marks its parent" do
    get new_boat_equipment_path(@boat, parent_id: equipment(:propulsion).id)

    assert_select ".app-sidebar .tree__item[aria-current=page][href=?]", boat_equipment_path(@boat, equipment(:propulsion))
  end

  test "the sidebar lists only the equipment of this boat" do
    get boat_equipment_path(@boat, equipment(:propulsion))

    assert_select ".app-sidebar .tree__name", text: equipment(:outboard).name, count: 0
    assert_select ".app-sidebar .tree__item", @boat.equipment.count
  end
end
