# Where an open task stands today, computed for display, never stored.
#
# - overdue:  the due date is past, or the hours are exceeded;
# - due_soon: the due date falls within the account's first reminder delay
#             (30 days by default), or the hours left are at most the
#             account's threshold (10 % of the interval by default);
# - upcoming: otherwise, or when the task has no due date nor hours.
#
# With both a date and hours ("12 months or 200 h"), the more urgent wins:
# the first reached.
class MaintenanceTask::Deadline
  STATUSES = %i[overdue due_soon upcoming].freeze

  # One dimension of the deadline: :date (left in days) or :hours (left in hours).
  Part = Data.define(:status, :unit, :left, :due)

  attr_reader :task, :today

  def initialize(task, today:)
    @task, @today = task, today
  end

  def status = driver&.status || :upcoming

  # The dimension that sets the status (nil without any due date or hours).
  def driver
    @driver ||= [ by_date, by_hours ].compact.min_by { |part| STATUSES.index(part.status) }
  end

  def by_date
    return unless task.due_on

    @by_date ||= begin
      left = (task.due_on - today).to_i
      Part.new(status_for(left, soon: soon_days), :date, left, task.due_on)
    end
  end

  def by_hours
    return unless task.due_hours

    @by_hours ||= begin
      left = task.due_hours - task.current_hours
      Part.new(status_for(left, soon: hours_threshold), :hours, left, task.due_hours)
    end
  end

  def overdue? = status == :overdue
  def due_soon? = status == :due_soon
  def upcoming? = status == :upcoming

  # Date the task falls due: its due date, or the day its hours should be
  # reached at the engine's recent pace, whichever comes first. Nil when
  # neither is known (no due date, and hours without a usable pace).
  def estimated_on
    return @estimated_on if defined?(@estimated_on)

    @estimated_on = [ task.due_on, hours_reached_on ].compact.min
  end

  # Sorts by status, then nearest deadline first. Within a status, tasks
  # with a known or estimated date come first, by date; then those due in
  # hours only, by hours left; then those with no deadline at all.
  def sort_key
    rank = if estimated_on then 0 elsif by_hours then 1 else 2 end
    [ STATUSES.index(status), rank, estimated_on, by_hours&.left || Float::INFINITY, task.id.to_i ]
  end

  private
    def status_for(left, soon:)
      if left.negative? then :overdue
      elsif left <= soon then :due_soon
      else :upcoming
      end
    end

    def hours_reached_on
      pace = by_hours && task.equipment.hours_per_day or return
      today + (by_hours.left / pace).ceil
    end

    def user = task.boat.user

    def soon_days = user.due_soon_days

    def hours_threshold
      interval = task.interval_hours
      interval ? interval * user.hours_threshold_pct / 100.0 : 0
    end
end
