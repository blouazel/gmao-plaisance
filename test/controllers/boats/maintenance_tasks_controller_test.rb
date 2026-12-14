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
    assert_select "a.gb-btn--primary[href=?]", new_boat_intervention_path(@boat, maintenance_task_id: maintenance_tasks(:oil_change).id), "Marquer comme fait"
    assert_select "a", text: "Modifier le signalement", count: 0
  end

  test "a closed task links to its intervention" do
    get boat_maintenance_task_path(@boat, maintenance_tasks(:oil_change_last_year))

    assert_select ".details a[href='#{boat_intervention_path(@boat, interventions(:oil_change_last_year))}']", "20 novembre 2025"
  end

  test "new fault, from an equipment" do
    get new_boat_maintenance_task_path(@boat, equipment_id: equipment(:impeller).id)

    assert_response :success
    assert_select "h1", "Signaler une panne"
    assert_select "input[type=hidden][name='maintenance_task[equipment_id]'][value='#{equipment(:impeller).id}']"
    assert_select "select#maintenance_task_equipment_id_2 option[selected]", "Turbine" # Propulsion > Moteur bâbord > Turbine
    assert_select "input[name='maintenance_task[priority]'][value='normal'][checked]"
  end

  test "report a fault with a photo: it shows in the schedule, without due date" do
    assert_difference -> { @boat.maintenance_tasks.corrective.open.count } do
      post boat_maintenance_tasks_path(@boat), params: { maintenance_task: {
        equipment_id: equipment(:impeller).id, title: "Débit d'eau faible", description: "Peu d'eau à l'échappement",
        priority: "high", due_on: "", photo: fixture_file_upload("photo.jpg", "image/jpeg"), kind: "preventive"
      } }
    end

    fault = @boat.maintenance_tasks.corrective.last
    assert_redirected_to boat_maintenance_task_path(@boat, fault)
    assert fault.priority_high?
    assert fault.photo.attached?

    get boat_maintenance_tasks_path(@boat)
    assert_select "#upcoming .gb-task", /Débit d'eau faible.*Turbine · Correctif · priorité haute.*Sans échéance/m

    get boat_maintenance_task_path(@boat, fault)
    assert_select ".details dd", "Haute"
    assert_select ".prose", /échappement/
    assert_select ".photo-grid img"
    assert_select "a.gb-btn--primary", "Marquer comme réparé"
    assert_select "a", "Modifier le signalement"
  end

  test "report a fault with errors" do
    post boat_maintenance_tasks_path(@boat), params: { maintenance_task: { equipment_id: equipment(:impeller).id, title: "" } }

    assert_response :unprocessable_entity
    assert_select ".form-errors", /Titre/
  end

  test "edit a fault, keeping its photo" do
    fault = @boat.maintenance_tasks.create!(kind: :corrective, equipment: equipment(:impeller), title: "Débit faible",
      photo: fixture_file_upload("photo.jpg", "image/jpeg"))

    patch boat_maintenance_task_path(@boat, fault), params: { maintenance_task: { title: "Débit très faible", due_on: "2026-12-20" } }

    assert_redirected_to boat_maintenance_task_path(@boat, fault)
    assert_equal [ "Débit très faible", Date.new(2026, 12, 20) ], [ fault.reload.title, fault.due_on ]
    assert fault.photo.attached?
  end

  test "preventive tasks are not edited here" do
    get edit_boat_maintenance_task_path(@boat, maintenance_tasks(:oil_change))
    assert_response :not_found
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

    post boat_maintenance_tasks_path(@boat), params: { maintenance_task: { equipment_id: equipment(:mistral_engine).id, title: "Fuite" } }
    assert_response :not_found
  end
end
