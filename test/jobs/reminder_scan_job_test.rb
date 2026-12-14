require "test_helper"

class ReminderScanJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  test "sends nothing before 7 am, the account's time" do
    travel_to ActiveSupport::TimeZone["Europe/Paris"].local(2026, 12, 12, 6, 5)

    assert_no_emails { ReminderScanJob.perform_now }
  end

  test "sends each account's reminders from 7 am, and never twice" do
    travel_to ActiveSupport::TimeZone["Europe/Paris"].local(2026, 12, 12, 7, 5)

    assert_emails(2) { ReminderScanJob.perform_now } # one per account
    assert_no_emails { ReminderScanJob.perform_now }
  end

  test "skips the accounts whose reminders are off" do
    travel_to ActiveSupport::TimeZone["Europe/Paris"].local(2026, 12, 12, 9)
    users(:two).update!(reminders_enabled: false)

    assert_emails(1) { ReminderScanJob.perform_now }
  end

  test "is scheduled every hour in production" do
    recurring = YAML.load_file(Rails.root.join("config/recurring.yml")).fetch("production")

    assert_equal "ReminderScanJob", recurring.dig("reminder_scan", "class")
    assert_equal "WeeklyDigestJob", recurring.dig("weekly_digest", "class")
  end
end
