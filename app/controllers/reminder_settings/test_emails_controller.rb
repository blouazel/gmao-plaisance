# "Send a test email": checks that the email settings work.
class ReminderSettings::TestEmailsController < ApplicationController
  rate_limit to: 3, within: 10.minutes, with: -> { redirect_to edit_reminder_settings_path, alert: t("reminder_settings.test_emails.create.rate_limited") }

  def create
    MaintenanceMailer.test_message(Current.user).deliver_later
    redirect_to edit_reminder_settings_path, notice: t(".success", email: Current.user.email_address)
  end
end
