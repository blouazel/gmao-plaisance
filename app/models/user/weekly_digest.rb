# The optional weekly summary: on Monday from 7 am in the account's time zone,
# what is overdue and due soon on each boat whose reminders are on.
#
#   User::WeeklyDigest.new(user).deliver # => true when sent
#
# users.weekly_digest_sent_on keeps the day it was last sent, so that it goes
# once a week, even when the job runs every hour; a Monday missed (server off)
# is caught up later in the week.
class User::WeeklyDigest
  attr_reader :user

  def initialize(user)
    @user = user
  end

  def due?(now = Time.current)
    local = now.in_time_zone(user.time_zone)
    today = local.to_date
    return false unless user.weekly_digest?
    return false if user.weekly_digest_sent_on && user.weekly_digest_sent_on >= today.beginning_of_week
    !today.monday? || local.hour >= User::REMINDER_HOUR
  end

  def deliver(now = Time.current)
    user.with_lock do
      next false unless due?(now)

      user.update!(weekly_digest_sent_on: now.in_time_zone(user.time_zone).to_date)
      MaintenanceMailer.weekly_digest(user, today: user.weekly_digest_sent_on).deliver_now
      true
    end
  end
end
