require "test_helper"

class MaintenanceTask::CompletionTest < ActiveSupport::TestCase
  setup { travel_to Date.new(2026, 12, 12) }

  def complete(task, **params)
    MaintenanceTask::Completion.new(task, params).tap(&:call)
  end

  test "closes the task and opens the next one from the actual operation" do
    task = maintenance_tasks(:oil_change) # due 20 November 2026 or 1200 h, done late

    completion = complete(task, performed_on: Date.new(2026, 12, 5), hours: 1251)

    assert completion.errors.empty?
    assert task.reload.done?
    next_task = completion.next_task
    assert next_task.open?
    assert next_task.preventive?
    assert_equal maintenance_plans(:oil_change), next_task.maintenance_plan
    assert_equal "Vidange huile moteur", next_task.title
    assert_equal Date.new(2026, 12, 5), next_task.baseline_on
    assert_equal 1251, next_task.baseline_hours
    # From the operation, not from the theoretical due date (20 November 2027, 1400 h).
    assert_equal Date.new(2027, 12, 5), next_task.due_on
    assert_equal 1451, next_task.due_hours
    assert_equal :upcoming, next_task.due_status
  end

  test "an early operation also counts from its own date" do
    task = maintenance_tasks(:rigging_check) # due 1 January 2027

    completion = complete(task, performed_on: Date.new(2026, 12, 10))

    assert_equal Date.new(2027, 12, 10), completion.next_task.due_on
    assert_nil completion.next_task.due_hours
  end

  test "hour-based plans need the hours read" do
    completion = complete(maintenance_tasks(:oil_change), performed_on: Date.new(2026, 12, 5))

    assert completion.errors.of_kind?(:hours, :blank)
    assert maintenance_tasks(:oil_change).reload.open?
  end

  test "seasonal: the next task is the next season" do
    task = maintenance_tasks(:wintering)
    travel_to Date.new(2027, 10, 20)

    completion = complete(task, performed_on: Date.new(2027, 10, 18))

    assert_equal Date.new(2028, 10, 15), completion.next_task.due_on
  end

  test "an inactive plan gets no next task" do
    task = maintenance_tasks(:rigging_check)
    MaintenancePlan.where(id: task.maintenance_plan_id).update_all(active: false)

    completion = complete(task.reload, performed_on: Date.new(2026, 12, 10))

    assert task.reload.done?
    assert_nil completion.next_task
    assert_empty task.maintenance_plan.maintenance_tasks.open
  end

  test "refuses a date in the future and a closed task" do
    completion = complete(maintenance_tasks(:rigging_check), performed_on: Date.new(2026, 12, 13))
    assert completion.errors.of_kind?(:performed_on, :in_future)

    completion = complete(maintenance_tasks(:oil_change_last_year), performed_on: Date.new(2026, 12, 1), hours: 1200)
    assert completion.errors.of_kind?(:base, :not_open)
  end

  test "a task closed meanwhile is not closed twice" do
    task = maintenance_tasks(:rigging_check)
    MaintenanceTask.where(id: task.id).update_all(state: MaintenanceTask.states[:done])

    assert_no_difference -> { MaintenanceTask.count } do
      completion = MaintenanceTask::Completion.new(task, performed_on: Date.new(2026, 12, 10))
      assert_not completion.call
      assert completion.errors.of_kind?(:base, :not_open)
    end
  end

  test "nothing is saved when the next task cannot be created" do
    task = maintenance_tasks(:rigging_check)
    MaintenancePlan.where(id: task.maintenance_plan_id).update_all("title = ''") # the next task would have no title
    completion = MaintenanceTask::Completion.new(task, performed_on: Date.new(2026, 12, 10))

    assert_raises(ActiveRecord::RecordInvalid) { completion.call }
    assert task.reload.open?
  end
end
