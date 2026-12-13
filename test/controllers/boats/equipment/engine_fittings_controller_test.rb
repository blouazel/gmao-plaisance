require "test_helper"

class Boats::Equipment::EngineFittingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @boat = boats(:alize)
    @engine = equipment(:starboard_engine)
  end

  test "an engine without catalog model offers to copy a manufacturer plan" do
    get boat_equipment_path(@boat, @engine)

    assert_select "form[action='#{boat_equipment_engine_fitting_path(@boat, @engine)}'] select[name='engine_fitting[engine_model_id]']"
  end

  test "an engine without hour meter offers it too, and gets plans on the calendar" do
    engine = @boat.equipment.create!(name: "Moteur", parent: equipment(:propulsion))
    get boat_equipment_path(@boat, engine)
    assert_select "form[action='#{boat_equipment_engine_fitting_path(@boat, engine)}']"

    post boat_equipment_engine_fitting_path(@boat, engine), params: { engine_fitting: { engine_model_id: catalog_engine_models(:yanmar_3ym30).id } }

    assert_not engine.reload.tracks_hours?
    assert_equal 3, engine.maintenance_plans.count
    assert engine.maintenance_plans.all? { it.interval_hours.nil? }
  end

  test "copy the plans of an engine of the catalog" do
    assert_difference -> { @engine.maintenance_plans.count }, 3 do
      post boat_equipment_engine_fitting_path(@boat, @engine), params: { engine_fitting: { engine_model_id: catalog_engine_models(:yanmar_3ym30).id } }
    end

    assert_redirected_to boat_equipment_path(@boat, @engine)
    assert_equal "Plan du Yanmar 3YM30 copié : 3 opérations d'entretien.", flash[:notice]

    follow_redirect!
    assert_select "dd", "Yanmar 3YM30"
    assert_select "form[action='#{boat_equipment_engine_fitting_path(@boat, @engine)}']", 0
    assert_select ".field__hint", /Source : Manuel d'utilisation Yanmar/
  end

  test "without an engine model, nothing is copied" do
    assert_no_difference -> { MaintenancePlan.count } do
      post boat_equipment_engine_fitting_path(@boat, @engine), params: { engine_fitting: { engine_model_id: "" } }
    end

    assert_redirected_to boat_equipment_path(@boat, @engine)
    assert_equal "Choisissez un moteur du catalogue.", flash[:alert]
  end

  test "the engine of another account is out of reach" do
    assert_no_difference -> { MaintenancePlan.count } do
      post boat_equipment_engine_fitting_path(boats(:other_users_boat), equipment(:mistral_engine)),
        params: { engine_fitting: { engine_model_id: catalog_engine_models(:yanmar_3ym30).id } }
    end

    assert_response :not_found
  end
end
