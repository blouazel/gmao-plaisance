require "test_helper"

class Boats::Equipment::CatalogFittingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @boat = boats(:alize)
    @engine = equipment(:starboard_engine)
  end

  test "an engine without catalog model offers to copy a manufacturer plan" do
    get boat_equipment_path(@boat, @engine)

    assert_select "form[action='#{boat_equipment_catalog_fitting_path(@boat, @engine)}'] select[name='catalog_fitting[product_id]']"
  end

  test "an engine without hour meter offers it too, and gets plans on the calendar" do
    engine = @boat.equipment.create!(name: "Moteur", parent: equipment(:propulsion))
    get boat_equipment_path(@boat, engine)
    assert_select "form[action='#{boat_equipment_catalog_fitting_path(@boat, engine)}']"

    post boat_equipment_catalog_fitting_path(@boat, engine), params: { catalog_fitting: { product_id: catalog_products(:yanmar_3ym30).id } }

    assert_not engine.reload.tracks_hours?
    assert_equal 3, engine.maintenance_plans.count
    assert engine.maintenance_plans.all? { it.interval_hours.nil? }
  end

  test "copy the plans of an engine of the catalog" do
    assert_difference -> { @engine.maintenance_plans.count }, 3 do
      post boat_equipment_catalog_fitting_path(@boat, @engine), params: { catalog_fitting: { product_id: catalog_products(:yanmar_3ym30).id } }
    end

    assert_redirected_to boat_equipment_path(@boat, @engine)
    assert_equal "Plan du Yanmar 3YM30 copié : 3 opérations d'entretien.", flash[:notice]

    follow_redirect!
    assert_select "dd", "Yanmar 3YM30"
    assert_select "form[action='#{boat_equipment_catalog_fitting_path(@boat, @engine)}']", 0
    assert_select ".field__hint", /Source : Manuel d'utilisation Yanmar/
  end

  test "without an engine model, nothing is copied" do
    assert_no_difference -> { MaintenancePlan.count } do
      post boat_equipment_catalog_fitting_path(@boat, @engine), params: { catalog_fitting: { product_id: "" } }
    end

    assert_redirected_to boat_equipment_path(@boat, @engine)
    assert_equal "Choisissez un modèle du catalogue.", flash[:alert]
  end

  test "the engine of another account is out of reach" do
    assert_no_difference -> { MaintenancePlan.count } do
      post boat_equipment_catalog_fitting_path(boats(:other_users_boat), equipment(:mistral_engine)),
        params: { catalog_fitting: { product_id: catalog_products(:yanmar_3ym30).id } }
    end

    assert_response :not_found
  end

  test "a propeller offers the propellers of the catalog only, and gets their plan" do
    propeller = @boat.equipment.create!(name: "Hélice", parent: equipment(:propulsion))
    get boat_equipment_path(@boat, propeller)
    assert_select "select[name='catalog_fitting[product_id]'] option[value='#{catalog_products(:max_prop_easy).id}']"
    assert_select "select[name='catalog_fitting[product_id]'] option[value='#{catalog_products(:yanmar_3ym30).id}']", 0

    post boat_equipment_catalog_fitting_path(@boat, propeller), params: { catalog_fitting: { product_id: catalog_products(:max_prop_easy).id } }

    assert_equal "Plan du Max-Prop Easy copié : 1 opération d'entretien.", flash[:notice]
    assert_equal [ "Max-Prop", "Easy" ], [ propeller.reload.brand, propeller.model_ref ]
    assert_equal [ "Graissage de l'hélice" ], propeller.maintenance_plans.map(&:title)
  end

  test "a product of another kind is refused" do
    assert_no_difference -> { MaintenancePlan.count } do
      post boat_equipment_catalog_fitting_path(@boat, @engine), params: { catalog_fitting: { product_id: catalog_products(:max_prop_easy).id } }
    end

    assert_equal "Choisissez un modèle du catalogue.", flash[:alert]
  end
end
