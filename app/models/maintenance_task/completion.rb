# Closes an open task and, when its plan is still active, opens the next one,
# in a single transaction: an active plan always has exactly one open task.
#
# The next task is counted from the operation as actually done (its date and
# the hours read), not from the theoretical due date.
#
#   completion = MaintenanceTask::Completion.new(task, performed_on: Date.current, hours: 1412)
#   completion.call # => true, completion.next_task
#
# Step 3 will record an Intervention here (costs, parts, photos).
class MaintenanceTask::Completion
  include ActiveModel::Model
  include ActiveModel::Attributes

  attribute :performed_on, :date
  attribute :hours, :integer

  attr_reader :task, :next_task

  validates :performed_on, presence: true
  validates :hours, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: 1_000_000 }, allow_nil: true
  validates :hours, presence: true, if: -> { plan&.interval_hours }
  validate :performed_on_not_in_future
  validate :task_is_open

  def initialize(task, params = {})
    @task = task
    super(params)
  end

  def plan = task.maintenance_plan

  def call
    return false if invalid?

    ApplicationRecord.transaction do
      task.lock!
      next errors.add(:base, :not_open) unless task.open?

      task.done!
      @next_task = schedule_next if plan&.active?
    end
    errors.empty?
  end

  private
    def schedule_next
      plan.maintenance_tasks.create!(plan.schedule_from(baseline_on: performed_on, baseline_hours: hours)
        .merge(boat: task.boat, equipment: task.equipment, kind: :preventive))
    end

    def performed_on_not_in_future
      errors.add(:performed_on, :in_future) if performed_on && performed_on > task.boat.user.today
    end

    def task_is_open
      errors.add(:base, :not_open) unless task.open?
    end
end
