# Something to do on a piece of equipment: the open occurrence of a
# preventive plan, or a corrective task (a fault to repair, step 3).
#
# Its status (overdue, due soon, upcoming) is never stored: see #deadline.
class MaintenanceTask < ApplicationRecord
  belongs_to :boat
  belongs_to :equipment
  belongs_to :maintenance_plan, optional: true

  enum :kind, { preventive: 0, corrective: 1 }, validate: true
  enum :state, { open: 0, done: 1, cancelled: 2 }, default: :open, validate: true

  normalizes :title, with: ->(value) { value.squish.presence }

  validates :title, presence: true, length: { maximum: 100 }
  validates :maintenance_plan, presence: true, if: :preventive?
  validates :maintenance_plan, absence: true, if: :corrective?
  validates :due_hours, :baseline_hours, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validate :equipment_on_boat
  validate :plan_on_equipment

  # Open tasks with what the status needs: plan, equipment and its latest
  # reading, boat and owner.
  scope :for_schedule, -> { open.includes(:maintenance_plan, boat: :user, equipment: :hour_meter_readings) }

  # Open tasks, most urgent first.
  def self.by_urgency(tasks, today: nil)
    tasks.sort_by { |task| task.deadline(today: today).sort_key }
  end

  def deadline(today: nil)
    Deadline.new(self, today: today || boat.user.today)
  end

  def due_status(today: nil) = deadline(today: today).status

  # Hours on the equipment's meter: the latest reading, never below the hours
  # the task is counted from.
  def current_hours
    [ equipment.latest_reading&.hours, baseline_hours ].compact.max || 0
  end

  # Hours interval of the plan, for the "due soon" threshold.
  def interval_hours
    maintenance_plan&.interval_hours || (due_hours - baseline_hours if due_hours && baseline_hours)
  end

  # Recomputes title and due date and hours from the plan and the baseline.
  def reschedule
    update!(maintenance_plan.schedule_from(baseline_on: baseline_on, baseline_hours: baseline_hours))
  end

  private
    def equipment_on_boat
      errors.add(:equipment, :invalid) if equipment && boat && equipment.boat_id != boat_id
    end

    def plan_on_equipment
      errors.add(:maintenance_plan, :invalid) if maintenance_plan && equipment && maintenance_plan.equipment_id != equipment_id
    end
end
