# Something to do on a piece of equipment: the open occurrence of a
# preventive plan, or a corrective task, a fault reported by the owner (title,
# description, priority, photo) that stays open until it is repaired.
#
# It is closed by an intervention (see MaintenanceTask::Completion). Its status
# (overdue, due soon, upcoming) is never stored: see #deadline.
class MaintenanceTask < ApplicationRecord
  include AttachmentRules

  belongs_to :boat
  belongs_to :equipment
  belongs_to :maintenance_plan, optional: true
  has_one :intervention, dependent: :nullify
  has_many :reminder_deliveries, dependent: :delete_all
  has_one_attached :photo

  enum :kind, { preventive: 0, corrective: 1 }, validate: true
  enum :state, { open: 0, done: 1, cancelled: 2 }, default: :open, validate: true
  enum :priority, { low: 0, normal: 1, high: 2 }, prefix: true, default: :normal, validate: true

  attachment_rules :photo, content_types: IMAGES
  removable_attachment :photo

  normalizes :title, with: ->(value) { value.squish.presence }
  normalizes :description, with: ->(value) { value.strip.presence }

  validates :title, presence: true, length: { maximum: 100 }
  validates :description, length: { maximum: 5_000 }
  validates :maintenance_plan, presence: true, if: :preventive?
  validates :maintenance_plan, absence: true, if: :corrective?
  validates :due_hours, :baseline_hours, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validate :equipment_on_boat
  validate :plan_on_equipment

  # A new due date or due hours is a new deadline: its reminders start over.
  after_update :forget_reminders, if: -> { saved_change_to_due_on? || saved_change_to_due_hours? }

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

  def priority_name = self.class.human_attribute_name("priority.#{priority}")

  # Recomputes title and due date and hours from the plan and the baseline.
  def reschedule
    update!(maintenance_plan.schedule_from(baseline_on: baseline_on, baseline_hours: baseline_hours))
  end

  private
    def forget_reminders
      reminder_deliveries.delete_all
    end

    def equipment_on_boat
      errors.add(:equipment, :invalid) if equipment && boat && equipment.boat_id != boat_id
    end

    def plan_on_equipment
      errors.add(:maintenance_plan, :invalid) if maintenance_plan && equipment && maintenance_plan.equipment_id != equipment_id
    end
end
