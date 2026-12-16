require "test_helper"

class MaintenanceMailerTest < ActionMailer::TestCase
  setup do
    travel_to Date.new(2026, 12, 12)
    @user = users(:one)
  end

  test "reminders: one task" do
    mail = MaintenanceMailer.reminders(@user, [ maintenance_tasks(:rigging_check) ], today: Date.new(2026, 12, 12))

    assert_equal [ @user.email_address ], mail.to
    assert_equal "Alizé : Contrôle gréement dormant, dans 20 j", mail.subject
    assert_match "Dans 20 j", mail.html_part.body.to_s
    assert_match "http://example.com/boats/#{boats(:alize).id}/maintenance_tasks/#{maintenance_tasks(:rigging_check).id}", mail.text_part.body.to_s
    assert_match "/reminder_settings/edit", mail.text_part.body.to_s
  end

  test "reminders: several tasks, the status always in words" do
    mail = MaintenanceMailer.reminders(@user, [ maintenance_tasks(:oil_change), maintenance_tasks(:rigging_check) ], today: Date.new(2026, 12, 12))

    assert_equal "Entretien : 2 échéances à surveiller", mail.subject
    assert_match "En retard · 22 j", mail.html_part.body.to_s
    assert_match "Vidange huile moteur : En retard · 22 j", mail.text_part.body.to_s
  end

  test "weekly digest: per boat, overdue and due soon" do
    mail = MaintenanceMailer.weekly_digest(@user, today: Date.new(2026, 12, 14))
    text = mail.text_part.body.to_s

    assert_match "le point de la semaine", mail.subject
    assert_match "ALIZÉ", text
    assert_match "1 en retard · 1 bientôt", text
    assert_match "Contrôle gréement dormant", text
  end

  test "weekly digest: the parts to order" do
    text = MaintenanceMailer.weekly_digest(@user, today: Date.new(2026, 12, 14)).text_part.body.to_s

    assert_match "À commander : Huile 15W40", text
    assert_no_match(/achet/i, text)
  end

  test "weekly digest leaves out the boats whose reminders are off" do
    boats(:alize).update!(reminders_enabled: false)

    assert_no_match "ALIZÉ", MaintenanceMailer.weekly_digest(@user, today: Date.new(2026, 12, 14)).text_part.body.to_s
  end

  test "test message" do
    mail = MaintenanceMailer.test_message(@user)

    assert_equal [ @user.email_address ], mail.to
    assert_match "fonctionne", mail.html_part.body.to_s
  end

  test "comes from MAILER_FROM, with the app's name" do
    ENV["MAILER_FROM"] = "bord@example.org"
    assert_equal "GMAO Plaisance <bord@example.org>", MaintenanceMailer.test_message(@user)[:from].value
  ensure
    ENV.delete("MAILER_FROM")
  end
end
