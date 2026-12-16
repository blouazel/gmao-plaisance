require "test_helper"

class Boats::Equipment::ReplacementsControllerTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Date.new(2026, 12, 12)
    sign_in_as users(:one)
    @boat = boats(:alize)
    @engine = equipment(:port_engine)
  end

  test "the equipment page offers to replace it" do
    get boat_equipment_path(@boat, @engine)

    assert_select "a[href='#{new_boat_equipment_replacement_path(@boat, @engine)}']", "Remplacer l'équipement"
  end

  test "the form shows the current unit and the plans to keep, all ticked" do
    get new_boat_equipment_replacement_path(@boat, @engine)

    assert_response :success
    assert_select "h1", "Remplacer Moteur bâbord"
    assert_select ".replacement-current", /Yanmar 3YM30/
    assert_select "input[name='replacement[hours]'][required]"
    assert_select "input[name='replacement[kept_plan_ids][]'][type=checkbox][checked]", 2
  end

  test "replace an engine with a new meter, leaving a plan" do
    post boat_equipment_replacement_path(@boat, @engine), params: { replacement: {
      replaced_on: "2026-12-01", brand: "Volvo Penta", model_ref: "D1-30", hours: "0", performed_by: "professional",
      provider_name: "Chantier du port", labor_cost: "450", kept_plan_ids: [ "", maintenance_plans(:wintering).id ]
    } }

    assert_redirected_to boat_equipment_path(@boat, @engine)
    assert_match(/Moteur bâbord remplacé\. Les plans gardés repartent du 1 décembre 2026\./, flash[:notice])
    assert_match(/Ces pièces ne servent plus à aucun plan actif : Filtre à huile et Huile 15W40/, flash[:notice])
    assert_equal "D1-30", @engine.reload.model_ref
    assert_not maintenance_plans(:oil_change).reload.active?

    follow_redirect!
    assert_select ".field__hint a", "Remplacé le 01/12/2026, avant : Yanmar 3YM30"

    intervention = @engine.replacements.first.intervention
    get boat_intervention_path(@boat, intervention)
    assert_select "h1", "Remplacement : Yanmar 3YM30 → Volvo Penta D1-30"
    assert_select "dd", /Yanmar 3YM30/
    assert_select "dd", HourMeterReading.format_hours(1248)

    get edit_boat_intervention_path(@boat, intervention)
    assert_select "form[action='#{boat_intervention_path(@boat, intervention)}'] input[name='_method'][value=delete]", 0
    delete boat_intervention_path(@boat, intervention)
    assert_response :unprocessable_entity
  end

  test "an invalid replacement shows the form again" do
    assert_no_difference -> { Intervention.count } do
      post boat_equipment_replacement_path(@boat, @engine), params: { replacement: { replaced_on: "2026-12-01", brand: "", model_ref: "", kept_plan_ids: [ "" ] } }
    end

    assert_response :unprocessable_entity
    assert_select ".form-errors li", /Heures au compteur/
    assert_select ".form-errors li", /Modèle doit être rempli/
  end

  test "the equipment of another account is out of reach" do
    other = equipment(:mistral_engine)

    get new_boat_equipment_replacement_path(other.boat, other)
    assert_response :not_found
  end
end
