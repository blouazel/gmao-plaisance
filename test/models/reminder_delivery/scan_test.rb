require "test_helper"

# Fixtures, on 12 December 2026: oil_change is overdue, rigging_check is due
# in 20 days (2027-01-01), wintering is upcoming (2027-10-15).
class ReminderDelivery::ScanTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  # Delivery method of an SMTP server that refuses the login.
  class RefusingSmtp
    def initialize(*) = nil
    def deliver!(*) = raise(Net::SMTPAuthenticationError.new("535 Authentication failed"))
  end

  setup do
    travel_to Time.zone.local(2026, 12, 12, 8)
    @user = users(:one)
  end

  def scan = ReminderDelivery::Scan.new(@user.reload)

  def kinds_for(task)
    task.reminder_deliveries.order(:kind, :days_before).pluck(:kind, :days_before)
  end

  test "sends one email with the tasks that reached a reminder" do
    tasks = nil
    assert_emails 1 do
      tasks = scan.deliver
    end

    assert_equal [ maintenance_tasks(:oil_change), maintenance_tasks(:rigging_check) ], tasks
    assert_equal [ [ "overdue", 0 ] ], kinds_for(maintenance_tasks(:oil_change))
    assert_equal [ [ "days_before", 30 ] ], kinds_for(maintenance_tasks(:rigging_check))
    assert_empty maintenance_tasks(:wintering).reminder_deliveries
    assert_equal [ @user.email_address ], ActionMailer::Base.deliveries.last.to
  end

  test "a replayed scan never sends twice" do
    scan.deliver

    assert_no_emails do
      assert_no_difference -> { ReminderDelivery.count } do
        assert_empty scan.deliver
      end
    end
  end

  test "the next delay sends again, then the day it becomes overdue" do
    scan.deliver

    travel_to Time.zone.local(2026, 12, 25, 8) # D-7
    assert_emails(1) { assert_equal [ maintenance_tasks(:rigging_check) ], scan.deliver }
    assert_equal [ [ "days_before", 7 ], [ "days_before", 30 ] ], kinds_for(maintenance_tasks(:rigging_check))

    travel_to Time.zone.local(2026, 12, 31, 8) # due tomorrow: nothing new
    assert_no_emails { scan.deliver }

    travel_to Time.zone.local(2027, 1, 2, 8) # one day late
    assert_emails(1) { assert_equal [ maintenance_tasks(:rigging_check) ], scan.deliver }
    assert_includes kinds_for(maintenance_tasks(:rigging_check)), [ "overdue", 0 ]
  end

  test "a task that crosses several delays at once gets one email and records them all" do
    maintenance_tasks(:rigging_check).update!(due_on: Date.new(2026, 12, 17)) # in 5 days

    assert_emails(1) { scan.deliver }
    assert_equal [ [ "days_before", 7 ], [ "days_before", 30 ] ], kinds_for(maintenance_tasks(:rigging_check))
  end

  test "follows the account's delays" do
    @user.update!(reminder_days: [ 14 ])

    scan.deliver
    assert_empty maintenance_tasks(:rigging_check).reminder_deliveries

    travel_to Time.zone.local(2026, 12, 18, 8) # D-14
    scan.deliver
    assert_equal [ [ "days_before", 14 ] ], kinds_for(maintenance_tasks(:rigging_check))
  end

  test "hours: reminds when less than the threshold is left, once" do
    task = boats(:alize).maintenance_tasks.create!(kind: :corrective, equipment: equipment(:port_engine),
      title: "Courroie d'alternateur", baseline_hours: 1060, due_hours: 1260) # 12 h left of 200: under 10 %

    assert_includes scan.deliver, task
    assert_equal [ [ "hours", 0 ] ], kinds_for(task)
    assert_not_includes scan.deliver, task
  end

  test "hours: nothing while more than the threshold is left" do
    task = boats(:alize).maintenance_tasks.create!(kind: :corrective, equipment: equipment(:port_engine),
      title: "Courroie d'alternateur", baseline_hours: 1048, due_hours: 1300) # 52 h left of 252

    assert_not_includes scan.deliver, task

    @user.update!(hours_threshold_pct: 25)
    assert_includes scan.deliver, task
  end

  test "a new due date starts the reminders over" do
    scan.deliver
    maintenance_tasks(:rigging_check).update!(due_on: Date.new(2027, 1, 5))

    assert_empty maintenance_tasks(:rigging_check).reminder_deliveries
    assert_emails(1) { assert_equal [ maintenance_tasks(:rigging_check) ], scan.deliver }
  end

  test "nothing for a boat whose reminders are off" do
    boats(:alize).update!(reminders_enabled: false)

    assert_no_emails { assert_empty scan.deliver }
  end

  test "nothing when the account's reminders are off" do
    @user.update!(reminders_enabled: false)

    assert_no_emails { assert_empty scan.deliver }
    assert_equal 0, ReminderDelivery.count
  end

  test "closed tasks are not reminded" do
    maintenance_tasks(:oil_change).update!(state: :cancelled)

    assert_not_includes scan.deliver, maintenance_tasks(:oil_change)
  end

  test "nothing is recorded when the email cannot be sent, so the next scan retries" do
    ActionMailer::Base.add_delivery_method :refusing_smtp, RefusingSmtp
    MaintenanceMailer.delivery_method = :refusing_smtp
    assert_raises(Net::SMTPAuthenticationError) { scan.deliver }
    assert_equal 0, ReminderDelivery.count

    MaintenanceMailer.delivery_method = :test

    assert_emails(1) { scan.deliver }
  end

  test "only the account's own tasks" do
    assert_not_includes scan.deliver, maintenance_tasks(:mistral_oil_change)
  end
end
