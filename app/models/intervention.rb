# An entry of the maintenance log: an operation done on a piece of equipment,
# on a date, at so many engine hours, by the owner or a professional.
#
# It closes a task (see MaintenanceTask::Completion) or is entered freely,
# without one. Its date and hours are fixed once saved: the next task of a
# plan is counted from them, and the hours become a reading of the meter.
class Intervention < ApplicationRecord
  include MoneyAttribute
  include AttachmentRules

  MAX_FILES = 12

  belongs_to :boat
  belongs_to :equipment
  belongs_to :maintenance_task, optional: true
  has_many_attached :photos
  has_many_attached :invoices

  enum :performed_by, { owner: 0, professional: 1 }, default: :owner, validate: true

  money_attribute :labor_cost
  attachment_rules :photos, content_types: IMAGES, max_count: MAX_FILES
  attachment_rules :invoices, content_types: DOCUMENTS, max_count: MAX_FILES

  scope :newest_first, -> { order(performed_on: :desc, id: :desc) }

  normalizes :title, :provider_name, with: ->(value) { value.squish.presence }
  normalizes :notes, with: ->(value) { value.strip.presence }

  before_validation :follow_task, on: :create, if: :maintenance_task
  before_validation :forget_hours_without_meter, on: :create
  before_validation :forget_provider, unless: :professional?

  validates :title, presence: true, length: { maximum: 100 }
  validates :performed_on, presence: true
  validates :provider_name, length: { maximum: 100 }
  validates :hours, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: 1_000_000 }, allow_nil: true
  validates :hours, presence: true, on: :create, if: -> { maintenance_task&.maintenance_plan&.interval_hours }
  validate :equipment_on_boat
  validate :task_on_boat
  validate :task_is_open, on: :create
  validate :performed_on_not_in_future, on: :create
  validate :hours_fit_the_meter, on: :create

  after_create :record_hour_meter_reading

  # Labor cost per year, most recent first: { 2026 => 32000, 2025 => 0 }.
  def self.labor_cost_by_year(interventions)
    interventions.group_by { |intervention| intervention.performed_on.year }
      .transform_values { |list| list.sum { |intervention| intervention.labor_cost_cents.to_i } }
      .sort.reverse.to_h
  end

  def closes_task? = maintenance_task_id.present?

  # The reading that the hours of this intervention add to the meter, unless
  # the same one was already taken that day.
  def hour_meter_reading
    return unless hours && equipment&.tracks_hours? && performed_on

    HourMeterReading.new(equipment: equipment, read_on: performed_on, hours: hours)
  end

  private
    # A task's intervention is about the same equipment, and has its title.
    def follow_task
      self.boat = maintenance_task.boat
      self.equipment = maintenance_task.equipment
      self.title = maintenance_task.title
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
      return if errors.include?(:hours) || already_read?

      reading = hour_meter_reading or return
      reading.validate
      reading.errors.where(:hours).each { |error| errors.import(error, attribute: :hours) }
    end

    def record_hour_meter_reading
      return if already_read?

      reading = hour_meter_reading or return
      equipment.with_lock { reading.save! }
    end

    def already_read?
      equipment.hour_meter_readings.exists?(read_on: performed_on, hours: hours) if hours && equipment
    end
end
