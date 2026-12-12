# Open tasks grouped by status, most urgent first: the "échéancier".
#
#   schedule = MaintenanceTask::Schedule.new(Current.user.maintenance_tasks, today: Current.user.today)
#   schedule.overdue # => [task, …]
class MaintenanceTask::Schedule
  attr_reader :today

  def initialize(tasks, today:)
    @today = today
    @tasks = MaintenanceTask.by_urgency(tasks.for_schedule.to_a, today: today)
  end

  MaintenanceTask::Deadline::STATUSES.each do |status|
    define_method(status) { grouped.fetch(status, []) }
  end

  def count(status) = public_send(status).size

  def any? = @tasks.any?

  private
    def grouped
      @grouped ||= @tasks.group_by { |task| task.due_status(today: today) }
    end
end
