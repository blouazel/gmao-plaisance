require "test_helper"

class Boats::MaintenancePlansControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    travel_to Date.new(2026, 12, 12)
    @boat, @engine = boats(:alize), equipment(:port_engine)
  end

  test "new offers hours on an engine, not on the rigging" do
    get new_boat_equipment_maintenance_plan_path(@boat, @engine)
    assert_response :success
    assert_select "input[name='maintenance_plan[interval_hours]']"
    assert_select "input[name='maintenance_plan[last_done_hours]']"

    get new_boat_equipment_maintenance_plan_path(@boat, equipment(:rigging))
    assert_select "input[name='maintenance_plan[interval_hours]']", 0
  end

  test "create opens the first task from the last known operation" do
    assert_difference -> { @engine.maintenance_plans.count } => 1, -> { MaintenanceTask.count } => 1 do
      post boat_equipment_maintenance_plans_path(@boat, @engine), params: { maintenance_plan: {
        title: "Changer la turbine", interval_months: "24", interval_hours: "500", season: "",
        last_done_on: "2026-05-02", last_done_hours: "1210", instructions: "Garder l'ancienne en rechange."
      } }
    end

    plan = @engine.maintenance_plans.find_by!(title: "Changer la turbine")
    assert_redirected_to boat_equipment_maintenance_plan_path(@boat, @engine, plan)
    task = plan.open_task
    assert_equal Date.new(2028, 5, 2), task.due_on
    assert_equal 1710, task.due_hours
  end

  test "new offers months or years for the calendar interval" do
    get new_boat_equipment_maintenance_plan_path(@boat, @engine)

    assert_select "input[name='maintenance_plan[interval_count]']"
    assert_select "select[name='maintenance_plan[interval_unit]'] option", 2
    assert_select "select[name='maintenance_plan[interval_unit]'] option[value='years']", "années"
  end

  test "create a plan every 3 years" do
    rigging = equipment(:rigging)
    post boat_equipment_maintenance_plans_path(@boat, rigging), params: { maintenance_plan: {
      title: "Changer les haubans", interval_count: "3", interval_unit: "years", season: "", last_done_on: "2026-04-10"
    } }

    plan = rigging.maintenance_plans.find_by!(title: "Changer les haubans")
    assert_equal 36, plan.interval_months
    assert_equal Date.new(2029, 4, 10), plan.open_task.due_on

    follow_redirect!
    assert_select ".details dd", "tous les 3 ans"
  end

  test "edit shows a plan of 36 months in years" do
    plan = equipment(:rigging).maintenance_plans.create!(title: "Révision du radeau", interval_months: 36)
    get edit_boat_equipment_maintenance_plan_path(@boat, equipment(:rigging), plan)

    assert_select "input[name='maintenance_plan[interval_count]'][value='3']"
    assert_select "select[name='maintenance_plan[interval_unit]'] option[selected][value='years']"
  end

  test "create with errors" do
    assert_no_difference -> { MaintenancePlan.count } do
      post boat_equipment_maintenance_plans_path(@boat, @engine), params: { maintenance_plan: { title: "Vidange" } }
    end
    assert_response :unprocessable_entity
    assert_select ".form-errors", /Indiquez un intervalle/
  end

  test "show lists the next due and the parts" do
    get boat_equipment_maintenance_plan_path(@boat, @engine, maintenance_plans(:oil_change))

    assert_response :success
    assert_select "h1", "Vidange huile moteur"
    assert_select ".details dd", "tous les 12 mois ou 200 h"
    assert_select ".gb-task .gb-pill--danger", "En retard · 22 j"
    assert_select ".parts__row", 2
    assert_select ".parts__row", text: /Huile 15W40[[:space:]]*en stock : 3[[:space:]]L[[:space:]]*5,5[[:space:]]L/
  end

  test "show: the quantity of a part to add follows its unit" do
    get boat_equipment_maintenance_plan_path(@boat, @engine, maintenance_plans(:oil_change))

    assert_select "form[data-controller=quantity-unit]" do
      assert_select "select[name='plan_part[part_id]'] option[value='#{parts(:oil).id}'][data-unit=liter]"
      assert_select "select[name='plan_part[part_id]'] option[value='#{parts(:oil_filter).id}'][data-unit=piece]"
      assert_select "select[name='plan_part[new_part_unit]'][data-quantity-unit-target=unit]"
      assert_select "input[name='plan_part[quantity]'][step='1'][min='1'][data-quantity-unit-positive=true]"
    end
  end

  test "update reschedules the open task" do
    patch boat_equipment_maintenance_plan_path(@boat, @engine, maintenance_plans(:oil_change)),
      params: { maintenance_plan: { interval_hours: "250" } }

    assert_redirected_to boat_equipment_maintenance_plan_path(@boat, @engine, maintenance_plans(:oil_change))
    assert_equal 1250, maintenance_tasks(:oil_change).reload.due_hours
  end

  test "update can deactivate a plan" do
    patch boat_equipment_maintenance_plan_path(@boat, @engine, maintenance_plans(:oil_change)), params: { maintenance_plan: { active: "0" } }

    assert maintenance_tasks(:oil_change).reload.cancelled?
  end

  test "destroy removes the plan and its tasks" do
    assert_difference -> { MaintenanceTask.count }, -2 do
      delete boat_equipment_maintenance_plan_path(@boat, @engine, maintenance_plans(:oil_change))
    end
    assert_redirected_to boat_equipment_path(@boat, @engine)
  end

  test "plans of another account are out of reach" do
    other_boat, other_engine = boats(:other_users_boat), equipment(:mistral_engine)

    get boat_equipment_maintenance_plan_path(other_boat, other_engine, maintenance_plans(:mistral_oil_change))
    assert_response :not_found

    get boat_equipment_maintenance_plan_path(@boat, @engine, maintenance_plans(:mistral_oil_change))
    assert_response :not_found

    assert_no_difference -> { MaintenancePlan.count } do
      post boat_equipment_maintenance_plans_path(@boat, other_engine), params: { maintenance_plan: { title: "Vidange", interval_hours: 100 } }
    end
    assert_response :not_found
  end
end
