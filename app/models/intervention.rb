# An entry of the maintenance log: an operation done on a piece of equipment,
# on a date, at so many engine hours, by the owner or a professional.
#
# It closes a task (see MaintenanceTask::Completion) or is entered freely,
# without one. Its hours are a reading of the meter, and the next task of a
# plan is counted from its date and hours: correcting them corrects both.
class Intervention < ApplicationRecord
  include MoneyAttribute
  include AttachmentRules

  MAX_FILES = 12

  belongs_to :boat
  belongs_to :equipment
  belongs_to :maintenance_task, optional: true
  has_one :hour_meter_reading, dependent: :destroy
  has_many_attached :photos
  has_many_attached :invoices

  enum :performed_by, { owner: 0, professional: 1 }, default: :owner, validate: true

  money_attribute :labor_cost
  attachment_rules :photos, content_types: IMAGES, max_count: MAX_FILES
  attachment_rules :invoices, content_types: DOCUMENTS, max_count: MAX_FILES

  scope :newest_first, -> { order(performed_on: :desc, id: :desc) }

  normalizes :title, :provider_name, with: ->(value) { value.squish.presence }
  normalizes :notes, with: ->(value) { value.strip.presence }

  before_validation :follow_task, if: :maintenance_task
  before_validation :forget_hours_without_meter
  before_validation :forget_provider, unless: :professional?

  validates :title, presence: true, length: { maximum: 100 }
  validates :performed_on, presence: true
  validates :provider_name, length: { maximum: 100 }
  validates :hours, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: 1_000_000 }, allow_nil: true
  validates :hours, presence: true, if: -> { maintenance_task&.maintenance_plan&.interval_hours }
  validate :equipment_on_boat
  validate :task_on_boat
  validate :task_is_open, on: :create
  validate :performed_on_not_in_future
  validate :hours_fit_the_meter

  after_save :sync_hour_meter_reading, if: -> { saved_change_to_hours? || saved_change_to_performed_on? || saved_change_to_equipment_id? }
  after_update :reschedule_next_task, if: -> { saved_change_to_hours? || saved_change_to_performed_on? }

  # Labor cost per year, most recent first: { 2026 => 32000, 2025 => 0 }.
  def self.labor_cost_by_year(interventions)
    interventions.group_by { |intervention| intervention.performed_on.year }
      .transform_values { |list| list.sum { |intervention| intervention.labor_cost_cents.to_i } }
      .sort.reverse.to_h
  end

  def closes_task? = maintenance_task_id.present?

  # The reading these hours make on the meter, built or corrected in memory:
  # the one already linked to this intervention, or the same reading taken
  # apart that day, or a new one. Nil without hours or without a meter.
  def meter_reading
    return unless hours && performed_on && equipment&.tracks_hours?

    reading = hour_meter_reading ||
      equipment.hour_meter_readings.find_by(read_on: performed_on, hours: hours, intervention_id: nil) ||
      HourMeterReading.new
    reading.assign_attributes(equipment: equipment, read_on: performed_on, hours: hours)
    reading
  end

  # The next task of the plan, when it was rescheduled after this intervention changed.
  attr_reader :rescheduled_task

  private
    # A task's intervention is about the same equipment. Its title is the
    # task's unless another one is typed.
    def follow_task
      self.boat = maintenance_task.boat
      self.equipment = maintenance_task.equipment
      self.title = maintenance_task.title if title.blank?
    end

    def forget_hours_without_meter
      self.hours = nil unless equipment&.tracks_hours?
    end

    def forget_provider
      self.provider_name = nil
    end

    def equipment_on_boat
      errors.add(:equipment, :invalid) if equipment && boat && equipment.boat_id != boat_id
    end

    def task_on_boat
      errors.add(:maintenance_task, :invalid) if maintenance_task && boat && maintenance_task.boat_id != boat_id
    end

    def task_is_open
      errors.add(:base, :task_not_open) if maintenance_task && !maintenance_task.open?
    end

    def performed_on_not_in_future
      today = boat&.user&.today || Date.current
      errors.add(:performed_on, :in_future) if performed_on && performed_on > today
    end

    def hours_fit_the_meter
      return if errors.include?(:hours)

      reading = meter_reading or return
      reading.validate
      reading.errors.where(:hours).each { |error| errors.import(error, attribute: :hours) }
    end

    # The meter follows the intervention: its reading is created, corrected,
    # moved to another equipment or removed with the hours.
    def sync_hour_meter_reading
      if (reading = meter_reading)
        reading.intervention = self
        equipment.with_lock { reading.save! }
      else
        hour_meter_reading&.destroy!
        self.hour_meter_reading = nil
      end
    end

    # A corrected date or hours move the plan's next task, if it is still
    # open and counted from this intervention.
    def reschedule_next_task
      plan = maintenance_task&.maintenance_plan or return
      next_task = plan.maintenance_tasks.open.first or return
      return unless next_task.baseline_on == performed_on_before_last_save && next_task.baseline_hours == hours_before_last_save

      next_task.update!(plan.schedule_from(baseline_on: performed_on, baseline_hours: hours))
      @rescheduled_task = next_task
    end
end
