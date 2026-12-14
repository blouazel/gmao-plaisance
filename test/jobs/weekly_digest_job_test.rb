require "test_helper"

class WeeklyDigestJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  test "sends the digest to the accounts that want it" do
    users(:one).update!(weekly_digest: true)
    travel_to ActiveSupport::TimeZone["Europe/Paris"].local(2026, 12, 14, 7, 10)

    assert_emails(1) { WeeklyDigestJob.perform_now }
    assert_no_emails { WeeklyDigestJob.perform_now }
  end
end
