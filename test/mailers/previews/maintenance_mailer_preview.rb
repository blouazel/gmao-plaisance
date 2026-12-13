# Preview all emails at http://localhost:3000/rails/mailers/maintenance_mailer
class MaintenanceMailerPreview < ActionMailer::Preview
  def reminders
    user = busiest_user
    tasks = ReminderDelivery::Scan.new(user).tasks.reject { |task| task.deadline.upcoming? }.presence || user.maintenance_tasks.open.first(2)
    MaintenanceMailer.reminders(user, tasks, today: user.today)
  end

  def weekly_digest
    user = busiest_user
    MaintenanceMailer.weekly_digest(user, today: user.today)
  end

  def test_message
    MaintenanceMailer.test_message(busiest_user)
  end

  private
    def busiest_user = User.all.max_by { |user| user.maintenance_tasks.open.count }
end
