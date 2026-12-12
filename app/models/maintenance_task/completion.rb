# Closes an open task with the intervention that was done and, when its plan
# is still active, opens the next one, in a single transaction: an active plan
# always has exactly one open task.
#
# The next task is counted from the operation as actually done (its date and
# the hours read), not from the theoretical due date.
#
#   completion = MaintenanceTask::Completion.new(task, performed_on: Date.current, hours: 1412, labor_cost: "120")
#   completion.call # => true, completion.intervention, completion.next_task
class MaintenanceTask::Completion
  attr_reader :task, :intervention, :next_task

  delegate :errors, to: :intervention

  def initialize(task, intervention_params = {})
    @task = task
    @intervention = task.boat.interventions.new(intervention_params)
    @intervention.maintenance_task = task
  end

  def plan = task.maintenance_plan

  def call
    return false if intervention.invalid?

    ApplicationRecord.transaction do
      task.lock!
      unless task.open?
        errors.add(:base, :task_not_open)
        raise ActiveRecord::Rollback
      end

      intervention.save!
      task.done!
      @next_task = schedule_next if plan&.active?
    end
    errors.empty?
  end

  private
    def schedule_next
      plan.maintenance_tasks.create!(plan.schedule_from(baseline_on: intervention.performed_on, baseline_hours: intervention.hours)
        .merge(boat: task.boat, equipment: task.equipment, kind: :preventive))
    end
end
