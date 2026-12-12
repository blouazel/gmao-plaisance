require "test_helper"

class Boats::MaintenanceTasksControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    travel_to Date.new(2026, 12, 12)
    @boat = boats(:alize)
  end

  test "index groups the open tasks of the boat" do
    get boat_maintenance_tasks_path(@boat)

    assert_response :success
    assert_select "#overdue .gb-task__title", "Vidange huile moteur"
    assert_select "#due_soon .gb-task__title", "Contrôle gréement dormant"
    assert_select "#upcoming .gb-task__title", "Hivernage moteur"
  end

  test "index filters by system" do
    get boat_maintenance_tasks_path(@boat, category: "propulsion")

    assert_select ".gb-task", 2
    assert_select "#due_soon", /Rien dans les 30 prochains jours/
  end

  test "show" do
    get boat_maintenance_task_path(@boat, maintenance_tasks(:oil_change))

    assert_response :success
    assert_select "h1", "Vidange huile moteur"
    assert_select ".gb-pill--danger", "En retard · 22 j"
    assert_select ".details dd", "20 novembre 2026"
    assert_select ".details dd", "20 novembre 2025 à 1 000 h"
    assert_select ".parts__row", 2
    assert_select "a.gb-btn--primary[href='#{new_boat_maintenance_task_completion_path(@boat, maintenance_tasks(:oil_change))}']", "Marquer comme fait"
  end

  test "a closed task has no completion button" do
    get boat_maintenance_task_path(@boat, maintenance_tasks(:oil_change_last_year))

    assert_select ".gb-pill--success", "Fait"
    assert_select "a", text: "Marquer comme fait", count: 0
  end

  test "tasks of another account are out of reach" do
    get boat_maintenance_tasks_path(boats(:other_users_boat))
    assert_response :not_found

    get boat_maintenance_task_path(@boat, maintenance_tasks(:mistral_oil_change))
    assert_response :not_found
  end
end
