require "test_helper"

class User::WeeklyDigestTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  setup do
    @user = users(:one)
    @user.update!(weekly_digest: true)
  end

  def paris(*args) = ActiveSupport::TimeZone["Europe/Paris"].local(*args)

  def deliver_at(time)
    travel_to(time) { User::WeeklyDigest.new(@user.reload).deliver }
  end

  test "goes on Monday from 7 am, the account's time, once" do
    assert_no_emails { assert_not deliver_at(paris(2026, 12, 14, 6, 59)) }
    assert_emails(1) { assert deliver_at(paris(2026, 12, 14, 7, 0)) }
    assert_equal Date.new(2026, 12, 14), @user.reload.weekly_digest_sent_on

    assert_no_emails do
      deliver_at(paris(2026, 12, 14, 8))
      deliver_at(paris(2026, 12, 17, 8))
      deliver_at(paris(2026, 12, 20, 23))
    end

    assert_emails(1) { deliver_at(paris(2026, 12, 21, 7)) }
  end

  test "follows the account's time zone" do
    @user.update!(time_zone: "America/Martinique") # UTC-4: 7 am there is 12 pm in Paris

    assert_no_emails { deliver_at(paris(2026, 12, 14, 11, 59)) }
    assert_emails(1) { deliver_at(paris(2026, 12, 14, 12, 0)) }
  end

  test "a missed Monday is caught up later in the week" do
    @user.update!(weekly_digest_sent_on: Date.new(2026, 12, 7))

    assert_emails(1) { deliver_at(paris(2026, 12, 16, 3)) }
  end

  test "nothing when the digest is off" do
    @user.update!(weekly_digest: false)

    assert_no_emails { assert_not deliver_at(paris(2026, 12, 14, 9)) }
  end
end
