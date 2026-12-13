# Sends the email reminders (see ReminderDelivery::Scan). Runs every hour
# (config/recurring.yml) and handles the accounts where it is 7 am or later:
# reminders go out at 7 am in each account's time zone, and those reached
# during the day (a new hour meter reading) go out within the hour. Replaying
# it never sends a reminder twice.
class ReminderScanJob < ApplicationJob
  queue_as :default

  def perform(now: Time.current)
    User.where(reminders_enabled: true).find_each do |user|
      next unless user.reminder_time?(now)

      ReminderDelivery::Scan.new(user).deliver
    rescue StandardError => error
      # One account failing (SMTP down) does not stop the others; it is retried next hour.
      Rails.error.report(error, context: { user_id: user.id })
    end
  end
end
