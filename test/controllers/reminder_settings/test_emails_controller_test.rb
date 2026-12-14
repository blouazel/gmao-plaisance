require "test_helper"

class ReminderSettings::TestEmailsControllerTest < ActionDispatch::IntegrationTest
  test "sends a test email to the account" do
    sign_in_as users(:one)

    post reminder_settings_test_email_path

    assert_enqueued_email_with MaintenanceMailer, :test_message, args: [ users(:one) ]
    assert_redirected_to edit_reminder_settings_path
  end
end
