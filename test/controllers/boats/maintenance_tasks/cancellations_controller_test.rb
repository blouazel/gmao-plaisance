require "test_helper"

class Boats::MaintenanceTasks::CancellationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @boat = boats(:alize)
  end

  test "withdraws a reported fault" do
    fault = @boat.maintenance_tasks.create!(kind: :corrective, equipment: equipment(:impeller), title: "Débit faible")

    post boat_maintenance_task_cancellation_path(@boat, fault)

    assert_redirected_to boat_maintenance_tasks_path(@boat)
    assert fault.reload.cancelled?
  end

  test "a preventive task cannot be cancelled" do
    post boat_maintenance_task_cancellation_path(@boat, maintenance_tasks(:oil_change))

    assert_response :not_found
    assert maintenance_tasks(:oil_change).reload.open?
  end
end
