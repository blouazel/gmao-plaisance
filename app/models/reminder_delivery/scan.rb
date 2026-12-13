# Finds the reminders an account is due today and sends them, in one email.
#
#   ReminderDelivery::Scan.new(user).deliver # => tasks reminded, [] if none
#
# A task is reminded when, since the last scan, it entered one of the account's
# reminder delays (J-30, J-7), its hours left went under the account's
# threshold, or it became overdue. Each of these is recorded once as a
# ReminderDelivery: the rows are inserted with ON CONFLICT DO NOTHING, and only
# the tasks with a new row are emailed. Insert and send share a transaction:
# if the email cannot be sent, nothing is recorded and the next scan retries.
#
# A task that crosses several delays between two scans (created 5 days before
# its due date) gets one email, and all the delays it crossed are recorded.
class ReminderDelivery::Scan
  attr_reader :user, :today

  def initialize(user, today: user.today)
    @user, @today = user, today
  end

  def deliver
    return [] unless user.reminders_enabled?

    ReminderDelivery.transaction do
      tasks = record(due_rows)
      MaintenanceMailer.reminders(user, tasks, today: today).deliver_now if tasks.any?
      tasks
    end
  end

  # Open tasks of the boats whose reminders are on, most urgent first.
  def tasks
    @tasks ||= MaintenanceTask.by_urgency(
      user.maintenance_tasks.where(boats: { reminders_enabled: true }).for_schedule.to_a, today: today)
  end

  # Every reminder the tasks have reached today, sent or not.
  def due_rows
    tasks.flat_map { |task| rows_for(task) }
  end

  private
    def rows_for(task)
      deadline = task.deadline(today: today)
      return [ row(task, :overdue) ] if deadline.overdue?

      rows = []
      if (date = deadline.by_date)
        user.reminder_days.each { |days| rows << row(task, :days_before, days) if date.left <= days }
      end
      rows << row(task, :hours) if deadline.by_hours&.status == :due_soon
      rows
    end

    def row(task, kind, days_before = 0)
      { maintenance_task_id: task.id, kind: ReminderDelivery.kinds.fetch(kind), days_before: days_before, sent_at: Time.current }
    end

    # Inserts the rows not recorded yet; returns the tasks they belong to.
    def record(rows)
      return [] if rows.empty?

      inserted = ReminderDelivery.insert_all(rows, unique_by: :index_reminder_deliveries_idempotence, returning: %w[maintenance_task_id])
      ids = inserted.rows.flatten.to_set
      tasks.select { |task| ids.include?(task.id) }
    end
end
