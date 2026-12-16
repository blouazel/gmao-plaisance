require "test_helper"

# Status cases of docs/spec.md, "Règles de calcul des échéances".
class MaintenanceTaskTest < ActiveSupport::TestCase
  setup { travel_to Date.new(2026, 12, 12) }

  def task_with(**attributes)
    maintenance_tasks(:rigging_check).tap { |task| task.assign_attributes(attributes) }
  end

  test "fixtures cover the three statuses" do
    assert_equal :overdue, maintenance_tasks(:oil_change).due_status
    assert_equal :due_soon, maintenance_tasks(:rigging_check).due_status
    assert_equal :upcoming, maintenance_tasks(:wintering).due_status
  end

  test "calendar: overdue from the day after the due date" do
    assert_equal :overdue, task_with(due_on: Date.new(2026, 12, 11)).due_status
    assert_equal :due_soon, task_with(due_on: Date.new(2026, 12, 12)).due_status
  end

  test "calendar: due soon within the first reminder delay, 30 days by default" do
    assert_equal :due_soon, task_with(due_on: Date.new(2027, 1, 11)).due_status # D+30
    assert_equal :upcoming, task_with(due_on: Date.new(2027, 1, 12)).due_status # D+31
  end

  test "calendar: the delay follows the account's reminder days" do
    users(:one).update!(reminder_days: [ 14, 3 ])

    assert_equal :due_soon, task_with(due_on: Date.new(2026, 12, 26)).due_status
    assert_equal :upcoming, task_with(due_on: Date.new(2026, 12, 27)).due_status
  end

  test "calendar: the day changes at midnight in the owner's time zone" do
    task = task_with(due_on: Date.new(2026, 12, 12))
    users(:one).update!(time_zone: "Pacific/Auckland")

    travel_to Time.utc(2026, 12, 12, 10, 59) # 23:59 in Auckland
    assert_equal :due_soon, task.due_status

    travel_to Time.utc(2026, 12, 12, 11, 0) # 13 December, 0:00 in Auckland
    assert_equal :overdue, task.due_status
  end

  test "hours: overdue once the meter is past the due hours" do
    task = maintenance_tasks(:mistral_oil_change) # every 100 h, due at 250 h, meter at 300 h
    assert_equal :overdue, task.due_status

    task.due_hours = 300
    assert_equal :due_soon, task.due_status
  end

  test "hours: due soon with at most 10 % of the interval left" do
    task = maintenance_tasks(:mistral_oil_change)

    task.due_hours = 310 # 10 h left of 100 h
    assert_equal :due_soon, task.due_status
    task.due_hours = 311
    assert_equal :upcoming, task.due_status
  end

  test "hours: the threshold follows the account" do
    users(:two).update!(hours_threshold_pct: 25)
    task = maintenance_tasks(:mistral_oil_change)

    task.due_hours = 325
    assert_equal :due_soon, task.due_status
    task.due_hours = 326
    assert_equal :upcoming, task.due_status
  end

  test "hours: without any reading, the meter is at the baseline" do
    task = maintenance_tasks(:mistral_oil_change)
    task.equipment.hour_meter_readings.delete_all

    assert_equal 150, task.current_hours
    assert_equal :upcoming, task.reload.due_status
  end

  test "hours: the latest reading counts, readings are not stored on the task" do
    task = maintenance_tasks(:mistral_oil_change)
    task.update!(due_hours: 400)
    assert_equal :upcoming, task.due_status

    equipment(:mistral_engine).hour_meter_readings.create!(read_on: Date.new(2026, 12, 12), hours: 392)
    assert_equal :due_soon, task.reload.due_status
  end

  test "calendar and hours: the first reached wins" do
    task = maintenance_tasks(:oil_change) # every 12 months or 200 h, meter at 1248 h

    # Date far away, hours exceeded.
    task.assign_attributes(due_on: Date.new(2027, 11, 20), due_hours: 1240)
    assert_equal :overdue, task.due_status
    assert_equal :hours, task.deadline.driver.unit

    # Hours far away, date close.
    task.assign_attributes(due_on: Date.new(2026, 12, 20), due_hours: 1400)
    assert_equal :due_soon, task.due_status
    assert_equal :date, task.deadline.driver.unit

    # Hours close (15 h left of 200 h), date far away.
    task.assign_attributes(due_on: Date.new(2027, 11, 20), due_hours: 1263)
    assert_equal :due_soon, task.due_status
    assert_equal :hours, task.deadline.driver.unit

    # Both far away.
    task.assign_attributes(due_on: Date.new(2027, 11, 20), due_hours: 1400)
    assert_equal :upcoming, task.due_status
  end

  test "seasonal: due soon a month before the season, overdue the day after" do
    task = maintenance_tasks(:wintering) # 15 October 2027

    travel_to Date.new(2027, 9, 14)
    assert_equal :upcoming, task.due_status
    travel_to Date.new(2027, 9, 15)
    assert_equal :due_soon, task.due_status
    travel_to Date.new(2027, 10, 16)
    assert_equal :overdue, task.due_status
  end

  test "a task without due date nor hours is upcoming" do
    task = boats(:alize).maintenance_tasks.new(kind: :corrective, equipment: equipment(:rigging), title: "Ridoir grippé")

    assert task.valid?
    assert_equal :upcoming, task.due_status
    assert_nil task.deadline.driver
  end

  test "days and hours left" do
    deadline = maintenance_tasks(:oil_change).deadline

    assert_equal(-22, deadline.by_date.left)
    assert_equal(-48, deadline.by_hours.left)
  end

  test "by urgency: overdue first, then due soon, then upcoming" do
    tasks = MaintenanceTask.by_urgency(boats(:alize).maintenance_tasks.for_schedule.to_a)

    assert_equal %w[oil_change rigging_check wintering].map { |name| maintenance_tasks(name) }, tasks
  end

  test "by urgency: nearest deadline first within a status, hours estimated at the engine's pace" do
    fault = ->(**attributes) { boats(:alize).maintenance_tasks.new(kind: :corrective, title: "Tâche", **attributes) }
    # Port engine: 48 h in 197 days, about 0.24 h a day.
    by_hours = fault.(equipment: equipment(:port_engine), baseline_hours: 1100, due_hours: 1268)  # 20 h left: 5 March 2027
    by_date = fault.(equipment: equipment(:rigging), due_on: Date.new(2027, 6, 1))
    both = fault.(equipment: equipment(:port_engine), due_on: Date.new(2028, 1, 1), baseline_hours: 1100, due_hours: 1300) # hours first: July 2027
    no_pace = fault.(equipment: equipment(:starboard_engine), baseline_hours: 1000, due_hours: 1300)
    undated = fault.(equipment: equipment(:rigging))
    tasks = [ undated, no_pace, maintenance_tasks(:wintering), both, by_date, by_hours ]

    assert_equal [ :upcoming ], tasks.map(&:due_status).uniq
    assert_equal Date.new(2027, 3, 5), by_hours.deadline.estimated_on
    assert_equal Date.new(2027, 7, 14), both.deadline.estimated_on
    assert_nil no_pace.deadline.estimated_on
    assert_equal [ by_hours, by_date, both, maintenance_tasks(:wintering), no_pace, undated ], MaintenanceTask.by_urgency(tasks)
  end

  test "by urgency: the most overdue first, an overdue in hours placed at its estimated date" do
    late_by_hours = boats(:alize).maintenance_tasks.new(kind: :corrective, title: "Tâche", equipment: equipment(:port_engine),
      baseline_hours: 1000, due_hours: 1240) # 8 h over: about 33 days ago
    late_by_date = boats(:alize).maintenance_tasks.new(kind: :corrective, title: "Tâche", equipment: equipment(:rigging),
      due_on: Date.new(2026, 12, 1))

    assert_equal :overdue, late_by_hours.due_status
    assert_equal Date.new(2026, 11, 10), late_by_hours.deadline.estimated_on
    assert_equal [ maintenance_tasks(:oil_change), late_by_hours, late_by_date ],
      MaintenanceTask.by_urgency([ late_by_date, late_by_hours, maintenance_tasks(:oil_change) ])
  end

  test "a preventive task needs a plan, a corrective one has none" do
    task = boats(:alize).maintenance_tasks.new(kind: :preventive, equipment: equipment(:rigging), title: "Contrôle")
    assert_not task.valid?
    assert task.errors.of_kind?(:maintenance_plan, :blank)

    task = boats(:alize).maintenance_tasks.new(kind: :corrective, equipment: equipment(:port_engine),
      maintenance_plan: maintenance_plans(:oil_change), title: "Fuite")
    assert_not task.valid?
    assert task.errors.of_kind?(:maintenance_plan, :present)
  end

  test "equipment and plan must belong to the task's boat, in the database too" do
    task = boats(:alize).maintenance_tasks.new(kind: :corrective, equipment: equipment(:mistral_engine), title: "Fuite")
    assert_not task.valid?
    assert task.errors.of_kind?(:equipment, :invalid)

    assert_raises(ActiveRecord::InvalidForeignKey) { task.save!(validate: false) }

    task = boats(:alize).maintenance_tasks.new(kind: :preventive, equipment: equipment(:starboard_engine),
      maintenance_plan: maintenance_plans(:oil_change), title: "Vidange")
    assert_not task.valid?
    assert task.errors.of_kind?(:maintenance_plan, :invalid)
  end

  test "a corrective task is a reported fault: no plan, a priority, an optional due date" do
    fault = boats(:alize).maintenance_tasks.new(kind: :corrective, equipment: equipment(:impeller), title: " Débit d'eau  faible ",
      description: "  Peu d'eau à l'échappement.  ")

    assert fault.valid?
    assert_equal "Débit d'eau faible", fault.title
    assert_equal "Peu d'eau à l'échappement.", fault.description
    assert fault.priority_normal?
    assert_equal "Normale", fault.priority_name
    assert_equal :upcoming, fault.due_status

    fault.due_on = Date.new(2026, 12, 20)
    assert_equal :due_soon, fault.due_status

    fault.maintenance_plan = maintenance_plans(:oil_change)
    assert fault.tap(&:validate).errors.of_kind?(:maintenance_plan, :present)
  end

  test "the photo of a fault must be an image and can be removed" do
    fault = boats(:alize).maintenance_tasks.new(kind: :corrective, equipment: equipment(:impeller), title: "Fuite")
    fault.photo.attach(fixture_file_upload("invoice.pdf", "application/pdf"))
    assert fault.tap(&:validate).errors.of_kind?(:photo, :content_type)

    fault.photo.attach(fixture_file_upload("photo.jpg", "image/jpeg"))
    fault.save!
    assert fault.photo.attached?

    fault.update!(remove_photo: true)
    assert_not fault.reload.photo.attached?
  end

  test "the database refuses an unknown priority" do
    assert_raises(ActiveRecord::StatementInvalid) { maintenance_tasks(:oil_change).update_column(:priority, 3) }
  end
end
