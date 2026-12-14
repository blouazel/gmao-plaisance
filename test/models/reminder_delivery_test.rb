require "test_helper"

class ReminderDeliveryTest < ActiveSupport::TestCase
  setup { @task = maintenance_tasks(:rigging_check) }

  test "days_before needs a delay, the other kinds none" do
    assert ReminderDelivery.new(maintenance_task: @task, kind: :days_before, days_before: 30, sent_at: Time.current).valid?
    assert_not ReminderDelivery.new(maintenance_task: @task, kind: :days_before, days_before: 0, sent_at: Time.current).valid?
    assert ReminderDelivery.new(maintenance_task: @task, kind: :overdue, sent_at: Time.current).valid?
    assert_not ReminderDelivery.new(maintenance_task: @task, kind: :hours, days_before: 7, sent_at: Time.current).valid?
  end

  test "the database refuses the same reminder twice" do
    ReminderDelivery.create!(maintenance_task: @task, kind: :days_before, days_before: 30, sent_at: Time.current)

    assert_raises ActiveRecord::RecordNotUnique do
      ReminderDelivery.new(maintenance_task: @task, kind: :days_before, days_before: 30, sent_at: Time.current).save(validate: false)
    end
  end

  test "is deleted with its task" do
    ReminderDelivery.create!(maintenance_task: @task, kind: :overdue, sent_at: Time.current)
    @task.intervention&.destroy
    assert_difference -> { ReminderDelivery.count }, -1 do
      @task.boat.destroy
    end
  end
end
