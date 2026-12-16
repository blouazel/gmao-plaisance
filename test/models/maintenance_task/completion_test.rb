require "test_helper"

class MaintenanceTask::CompletionTest < ActiveSupport::TestCase
  setup { travel_to Date.new(2026, 12, 12) }

  def complete(task, **params)
    MaintenanceTask::Completion.new(task, params).tap(&:call)
  end

  test "records the intervention, closes the task and opens the next one from the actual operation" do
    task = maintenance_tasks(:oil_change) # due 20 November 2026 or 1200 h, done late

    completion = complete(task, performed_on: Date.new(2026, 12, 5), hours: 1251, performed_by: "professional", labor_cost: "45", notes: "Huile 15W40")

    assert completion.errors.empty?
    assert task.reload.done?

    intervention = completion.intervention
    assert intervention.persisted?
    assert_equal task, intervention.maintenance_task
    assert_equal intervention, task.intervention
    assert_equal [ boats(:alize), equipment(:port_engine), "Vidange huile moteur" ], [ intervention.boat, intervention.equipment, intervention.title ]
    assert_equal 4500, intervention.labor_cost_cents
    assert_equal 1251, equipment(:port_engine).current_hours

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

  test "the task sets the equipment, and the title unless another one is typed" do
    completion = complete(maintenance_tasks(:rigging_check), performed_on: Date.new(2026, 12, 10),
      equipment_id: equipment(:port_engine).id, title: "Contrôle et réglage du gréement")

    assert_equal equipment(:rigging), completion.intervention.equipment
    assert_equal "Contrôle et réglage du gréement", completion.intervention.title
    assert_equal "Contrôle gréement dormant", completion.next_task.title # the plan's

    completion = complete(maintenance_tasks(:wintering), performed_on: Date.new(2026, 10, 20), title: " ")
    assert_equal "Hivernage moteur", completion.intervention.title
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
    assert_not completion.intervention.persisted?
  end

  test "hours below the meter are refused and nothing is saved" do
    assert_no_difference [ "Intervention.count", "MaintenanceTask.count", "HourMeterReading.count" ] do
      completion = complete(maintenance_tasks(:oil_change), performed_on: Date.new(2026, 12, 5), hours: 1100)
      assert completion.errors.of_kind?(:hours, :below_previous)
    end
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

  test "a corrective task is repaired once, with no next task" do
    fault = boats(:alize).maintenance_tasks.create!(kind: :corrective, equipment: equipment(:impeller), title: "Débit d'eau faible")

    completion = complete(fault, performed_on: Date.new(2026, 12, 11), performed_by: :professional, provider_name: "Chantier du port")

    assert completion.errors.empty?
    assert fault.reload.done?
    assert_nil completion.next_task
    assert_equal "Débit d'eau faible", completion.intervention.title
  end

  test "refuses a date in the future and a closed task" do
    completion = complete(maintenance_tasks(:rigging_check), performed_on: Date.new(2026, 12, 13))
    assert completion.errors.of_kind?(:performed_on, :in_future)

    completion = complete(maintenance_tasks(:oil_change_last_year), performed_on: Date.new(2026, 12, 1), hours: 1200)
    assert completion.errors.of_kind?(:base, :task_not_open)
  end

  test "a task closed meanwhile is not closed twice" do
    task = maintenance_tasks(:rigging_check)
    completion = MaintenanceTask::Completion.new(task, performed_on: Date.new(2026, 12, 10))
    assert completion.intervention.valid?
    MaintenanceTask.where(id: task.id).update_all(state: MaintenanceTask.states[:done])

    assert_no_difference [ "MaintenanceTask.count", "Intervention.count" ] do
      assert_not completion.call
    end
    assert completion.errors.of_kind?(:base, :task_not_open)
  end

  test "nothing is saved when the next task cannot be created" do
    task = maintenance_tasks(:rigging_check)
    MaintenancePlan.where(id: task.maintenance_plan_id).update_all("title = ''") # the next task would have no title
    completion = MaintenanceTask::Completion.new(task, performed_on: Date.new(2026, 12, 10))

    assert_no_difference -> { Intervention.count } do
      assert_raises(ActiveRecord::RecordInvalid) { completion.call }
    end
    assert task.reload.open?
  end

  test "the parts used are taken out of the stock in the same transaction" do
    task = maintenance_tasks(:oil_change)

    completion = complete(task, performed_on: Date.new(2026, 12, 5), hours: 1251, stock_movements_attributes: {
      "1" => { part_id: parts(:oil_filter).id, used_quantity: "1" },
      "2" => { part_id: parts(:oil).id, used_quantity: "3" }
    })

    assert completion.errors.empty?
    assert_equal 1, parts(:oil_filter).reload.quantity_on_hand
    assert_equal 0, parts(:oil).reload.quantity_on_hand
    movement = completion.intervention.stock_movements.find_by!(part: parts(:oil))
    assert movement.consumption?
    assert_equal Date.new(2026, 12, 5), movement.occurred_on
  end

  test "a failed completion takes nothing out of the stock" do
    task = maintenance_tasks(:oil_change)

    completion = complete(task, performed_on: Date.new(2026, 12, 5), hours: 10, # below the last reading
      stock_movements_attributes: { "1" => { part_id: parts(:oil_filter).id, used_quantity: "1" } })

    assert_not completion.errors.empty?
    assert_equal 2, parts(:oil_filter).reload.quantity_on_hand
    assert task.reload.open?
  end

  test "the stock may go below zero: what was used is recorded" do
    completion = complete(maintenance_tasks(:oil_change), performed_on: Date.new(2026, 12, 5), hours: 1251,
      stock_movements_attributes: { "1" => { part_id: parts(:oil).id, used_quantity: "5.5" } })

    assert completion.errors.empty?
    assert_equal BigDecimal("-2.5"), parts(:oil).reload.quantity_on_hand
  end
end
