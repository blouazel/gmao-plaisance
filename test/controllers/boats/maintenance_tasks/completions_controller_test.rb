require "test_helper"

class Boats::MaintenanceTasks::CompletionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    travel_to Date.new(2026, 12, 12)
    @boat, @task = boats(:alize), maintenance_tasks(:oil_change)
  end

  test "new defaults to today and the latest reading" do
    get new_boat_maintenance_task_completion_path(@boat, @task)

    assert_response :success
    assert_select "input[name='completion[performed_on]'][value='2026-12-12']"
    assert_select "input[name='completion[hours]'][value='1248'][required]"
  end

  test "create closes the task and opens the next one" do
    assert_difference -> { MaintenanceTask.open.count }, 0 do
      post boat_maintenance_task_completion_path(@boat, @task), params: { completion: { performed_on: "2026-12-10", hours: "1250" } }
    end

    assert_redirected_to boat_maintenance_tasks_path(@boat)
    assert @task.reload.done?
    assert_equal "Vidange huile moteur : fait. Prochaine échéance : 10 décembre 2027 ou 1 450 h.", flash[:notice]
  end

  test "create with errors" do
    post boat_maintenance_task_completion_path(@boat, @task), params: { completion: { performed_on: "2026-12-10", hours: "" } }

    assert_response :unprocessable_entity
    assert_select ".form-errors", /Heures relevées/
    assert @task.reload.open?
  end

  test "a closed task cannot be closed again" do
    post boat_maintenance_task_completion_path(@boat, maintenance_tasks(:oil_change_last_year)),
      params: { completion: { performed_on: "2026-12-10", hours: "1250" } }
    assert_response :not_found
  end

  test "tasks of another account are out of reach" do
    post boat_maintenance_task_completion_path(@boat, maintenance_tasks(:mistral_oil_change)),
      params: { completion: { performed_on: "2026-12-10", hours: "320" } }
    assert_response :not_found
    assert maintenance_tasks(:mistral_oil_change).reload.open?
  end
end
