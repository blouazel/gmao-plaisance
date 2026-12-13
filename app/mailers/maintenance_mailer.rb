# Maintenance emails: reminders before a deadline, the optional weekly digest,
# and a test message to check the email settings.
class MaintenanceMailer < ApplicationMailer
  helper ApplicationHelper, MaintenancePlansHelper, MaintenanceMailerHelper

  # +tasks+: the open tasks that reached a reminder, most urgent first.
  def reminders(user, tasks, today:)
    @user, @tasks, @today = user, tasks, today
    subject = if tasks.one?
      t(".subject_one", boat: tasks.first.boat.name, title: tasks.first.title,
        status: Gb::StatusPillComponent.label_for(tasks.first.deadline(today: today)).downcase)
    else
      t(".subject_other", count: tasks.size)
    end

    mail to: user.email_address, subject: subject
  end

  def weekly_digest(user, today:)
    @user, @today = user, today
    @boats = user.boats.where(reminders_enabled: true).to_a
    @schedules = @boats.index_with { |boat| MaintenanceTask::Schedule.new(boat.maintenance_tasks, today: today) }
    @shopping_list = Part::ShoppingList.new(user)

    mail to: user.email_address, subject: t(".subject", date: l(today, format: :day_month))
  end

  def test_message(user)
    @user = user
    mail to: user.email_address, subject: t(".subject")
  end
end
