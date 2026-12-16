require "test_helper"

class MaintenancePlanTest < ActiveSupport::TestCase
  setup { travel_to Date.new(2026, 12, 12) }

  def new_plan(equipment: equipment(:port_engine), **attributes)
    equipment.maintenance_plans.new({ title: "Changer la turbine" }.merge(attributes))
  end

  test "needs a title and a trigger" do
    plan = new_plan(title: " ")

    assert_not plan.valid?
    assert plan.errors.added?(:title, :blank)
    assert plan.errors.added?(:base, :no_trigger)
  end

  test "a season excludes the intervals" do
    plan = new_plan(season: :wintering, interval_months: 12)

    assert_not plan.valid?
    assert plan.errors.of_kind?(:season, :exclusive)
  end

  test "hours need an hour meter" do
    plan = new_plan(equipment: equipment(:rigging), interval_hours: 200)

    assert_not plan.valid?
    assert plan.errors.of_kind?(:interval_hours, :no_hour_meter)
  end

  test "intervals are positive whole numbers" do
    assert_not new_plan(interval_months: 0).valid?
    assert_not new_plan(interval_hours: -10).valid?
    assert_not new_plan(interval_hours: 12.5).valid?
  end

  test "the calendar interval can be entered in years, stored in months" do
    plan = new_plan(interval_count: 3, interval_unit: "years")

    assert plan.valid?
    assert_equal 36, plan.interval_months
    assert_equal [ 3, "years" ], [ plan.interval_count, plan.interval_unit ]
    assert_equal 6, new_plan(interval_count: "6", interval_unit: "months").tap(&:validate).interval_months
  end

  test "an interval in years is at most 20 years, as in months" do
    plan = new_plan(interval_count: 21, interval_unit: "years")

    assert_not plan.valid?
    assert plan.errors.of_kind?(:interval_count, :less_than_or_equal_to)
    assert new_plan(interval_count: 20, interval_unit: "years").valid?
    assert_not new_plan(interval_count: 0, interval_unit: "years").valid?
    assert_not new_plan(interval_count: 2, interval_unit: "weeks").valid?
  end

  test "an emptied interval in a unit leaves no calendar interval" do
    plan = maintenance_plans(:oil_change)
    plan.assign_attributes(interval_count: "", interval_unit: "years")

    assert plan.valid?
    assert_nil plan.interval_months
  end

  test "existing intervals read in years from two whole years on" do
    assert_equal [ 3, "years" ], new_plan(interval_months: 36).then { [ it.interval_count, it.interval_unit ] }
    assert_equal [ 12, "months" ], new_plan(interval_months: 12).then { [ it.interval_count, it.interval_unit ] }
    assert_equal [ 18, "months" ], new_plan(interval_months: 18).then { [ it.interval_count, it.interval_unit ] }
    assert_equal [ nil, "months" ], new_plan(season: :wintering).then { [ it.interval_count, it.interval_unit ] }
  end

  test "a plan every 3 years is due 3 years after the last operation" do
    plan = new_plan(equipment: equipment(:rigging), interval_count: 3, interval_unit: "years", last_done_on: Date.new(2025, 2, 28))
    plan.save!

    assert_equal Date.new(2028, 2, 28), plan.open_task.due_on
  end

  test "the database refuses a plan without a trigger" do
    plan = new_plan(interval_months: 12)
    plan.save!

    assert_raises(ActiveRecord::StatementInvalid) { plan.update_columns(interval_months: nil) }
  end

  test "next due after: calendar" do
    plan = maintenance_plans(:rigging_check)

    assert_equal({ due_on: Date.new(2027, 3, 31), due_hours: nil }, plan.next_due_after(performed_on: Date.new(2026, 3, 31)))
    # End of month: 31 January + 1 month is 28 February.
    plan.interval_months = 1
    assert_equal Date.new(2027, 2, 28), plan.next_due_after(performed_on: Date.new(2027, 1, 31))[:due_on]
  end

  test "next due after: hours" do
    plan = maintenance_plans(:mistral_oil_change)

    assert_equal({ due_on: nil, due_hours: 410 }, plan.next_due_after(performed_on: Date.new(2026, 9, 1), hours: 310))
    assert_equal({ due_on: nil, due_hours: nil }, plan.next_due_after(performed_on: Date.new(2026, 9, 1), hours: nil))
  end

  test "next due after: calendar and hours" do
    plan = maintenance_plans(:oil_change)

    assert_equal({ due_on: Date.new(2027, 12, 12), due_hours: 1448 },
      plan.next_due_after(performed_on: Date.new(2026, 12, 12), hours: 1248))
  end

  test "next due after: seasonal" do
    plan = maintenance_plans(:wintering)

    assert_equal({ due_on: Date.new(2027, 10, 15), due_hours: nil }, plan.next_due_after(performed_on: Date.new(2026, 10, 25)))
  end

  test "a new plan opens its first task from the installation date and 0 h" do
    equipment(:port_engine).update!(installed_on: Date.new(2026, 5, 1))
    plan = new_plan(interval_months: 24, interval_hours: 600)

    assert_difference -> { MaintenanceTask.count } do
      plan.save!
    end

    task = plan.open_task
    assert task.preventive?
    assert_equal "Changer la turbine", task.title
    assert_equal boats(:alize), task.boat
    assert_equal Date.new(2026, 5, 1), task.baseline_on
    assert_equal 0, task.baseline_hours
    assert_equal Date.new(2028, 5, 1), task.due_on
    assert_equal 600, task.due_hours
  end

  test "a new plan opens its first task from the last known operation" do
    equipment(:port_engine).update!(installed_on: Date.new(2018, 5, 1))
    plan = new_plan(interval_months: 24, interval_hours: 600, last_done_on: Date.new(2026, 6, 15), last_done_hours: 1210)
    plan.save!

    assert_equal Date.new(2028, 6, 15), plan.open_task.due_on
    assert_equal 1810, plan.open_task.due_hours
  end

  test "without any date, a calendar plan counts from today" do
    plan = new_plan(equipment: equipment(:rigging), interval_months: 6)
    plan.save!

    assert_equal Date.new(2026, 12, 12), plan.open_task.baseline_on
    assert_equal Date.new(2027, 6, 12), plan.open_task.due_on
  end

  test "a seasonal plan waits for the next season, or follows the last one done" do
    plan = new_plan(title: "Remise en service", season: :recommissioning)
    plan.save!
    assert_equal Date.new(2027, 4, 1), plan.open_task.due_on

    plan = new_plan(title: "Hivernage", season: :wintering, last_done_on: Date.new(2026, 11, 3))
    plan.save!
    assert_equal Date.new(2027, 10, 15), plan.open_task.due_on
  end

  test "the last known operation cannot be in the future" do
    plan = new_plan(interval_months: 12, last_done_on: Date.new(2026, 12, 13))

    assert_not plan.valid?
    assert plan.errors.of_kind?(:last_done_on, :in_future)
  end

  test "deactivating cancels the open task, reactivating opens one from the same baseline" do
    plan = maintenance_plans(:oil_change)

    plan.update!(active: false)
    assert maintenance_tasks(:oil_change).reload.cancelled?
    assert_nil plan.maintenance_tasks.open.first

    plan.update!(active: true)
    task = plan.maintenance_tasks.open.first
    assert_equal Date.new(2026, 11, 20), task.due_on
    assert_equal 1200, task.due_hours
  end

  test "changing the interval reschedules the open task from its baseline" do
    plan = maintenance_plans(:oil_change)

    plan.update!(interval_months: 24, interval_hours: 250, title: "Vidange")

    task = maintenance_tasks(:oil_change).reload
    assert_equal Date.new(2027, 11, 20), task.due_on
    assert_equal 1250, task.due_hours
    assert_equal "Vidange", task.title
    assert maintenance_tasks(:oil_change_last_year).reload.due_on == Date.new(2025, 11, 20)
  end

  test "an active plan has at most one open task" do
    plan = maintenance_plans(:oil_change)

    assert_raises(ActiveRecord::RecordNotUnique) do
      plan.maintenance_tasks.create!(boat: boats(:alize), equipment: plan.equipment, kind: :preventive, title: "Doublon")
    end
  end
end
