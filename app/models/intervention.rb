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
  # Set when it is the replacement of the equipment by another unit.
  has_one :equipment_replacement, dependent: :destroy, inverse_of: :intervention
  # Parts used, taken out of the stock. Deleting the intervention puts them
  # back in; destroying its equipment or boat does not (see #keep_parts_used).
  has_many :stock_movements, -> { order(:id) }, dependent: :destroy, inverse_of: :intervention
  has_many_attached :photos
  has_many_attached :invoices

  enum :performed_by, { owner: 0, professional: 1 }, default: :owner, validate: true

  accepts_nested_attributes_for :stock_movements, reject_if: ->(attributes) { StockMovement.blank_consumption?(attributes) }

  money_attribute :labor_cost
  # Price of the new unit, on a replacement.
  money_attribute :equipment_price
  attachment_rules :photos, content_types: IMAGES, max_count: MAX_FILES
  attachment_rules :invoices, content_types: DOCUMENTS, max_count: MAX_FILES

  scope :newest_first, -> { order(performed_on: :desc, id: :desc) }

  normalizes :title, :provider_name, with: ->(value) { value.squish.presence }
  normalizes :notes, with: ->(value) { value.strip.presence }

  before_validation :follow_task, if: :maintenance_task
  before_validation :forget_hours_without_meter
  before_validation :forget_professional_work, unless: :professional?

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
  validate :one_row_per_part
  validate :replacement_stays_on_its_equipment

  before_destroy :keep_parts_used, if: :destroyed_by_association, prepend: true
  before_destroy :keep_replacement, unless: :destroyed_by_association, prepend: true
  after_save :sync_hour_meter_reading, if: -> { saved_change_to_hours? || saved_change_to_performed_on? || saved_change_to_equipment_id? }
  after_update :date_stock_movements, if: :saved_change_to_performed_on?
  after_update :reschedule_next_task, if: -> { saved_change_to_hours? || saved_change_to_performed_on? }
  after_update :date_replacement, if: -> { saved_change_to_performed_on? && replacement? }

  # Labor and equipment bought per year, most recent first:
  # { 2026 => { labor: 32000, equipment: 189000 }, 2025 => { labor: 0, equipment: 0 } }.
  def self.costs_by_year(interventions)
    interventions.group_by { |intervention| intervention.performed_on.year }
      .transform_values do |list|
        { labor: list.sum { it.billed_labor_cents.to_i }, equipment: list.sum { it.equipment_price_cents.to_i } }
      end
      .sort.reverse.to_h
  end

  # What the log shows it cost: labor and equipment bought (the parts are counted in the stock).
  def cost_cents
    billed_labor_cents.to_i + equipment_price_cents.to_i if billed_labor_cents || equipment_price_cents
  end

  # Labor is paid to a professional only. An intervention done by the owner
  # has none, even one saved with a labor cost before that rule.
  def billed_labor_cents
    labor_cost_cents if professional?
  end

  def closes_task? = maintenance_task_id.present?

  def replacement? = equipment_replacement.present?

  # Closing a task or recording a replacement ties it to its equipment, and it cannot be deleted.
  def tied_to_equipment? = closes_task? || replacement?

  # Rows of the parts +task+'s plan expects, proposed as used ("pré-remplies
  # depuis le plan, modifiables"): what was entered for that task, else the
  # plan's quantity.
  def planned_consumptions(task)
    plan = task.maintenance_plan or return []
    plan.plan_parts.includes(:part).map do |plan_part|
      entered = stock_movements.find { |movement| movement.part_id == plan_part.part_id } if maintenance_task_id == task.id
      entered || StockMovement.new(part: plan_part.part, used_quantity: plan_part.quantity)
    end
  end

  # The row for a part used outside the plan of +task+: the one entered, or a blank one.
  def extra_consumption(task = nil)
    planned = task&.maintenance_plan&.plan_parts&.map(&:part_id).to_a
    stock_movements.find { |movement| movement.new_record? && planned.exclude?(movement.part_id) } || StockMovement.new
  end

  # Cost of the parts used, at their current unit price. Nil when no part used has a price.
  def parts_cost_cents
    priced = stock_movements.select { |movement| movement.part.unit_price_cents }
    priced.sum { |movement| (movement.used_quantity * movement.part.unit_price_cents).round } if priced.any?
  end

  # The reading these hours make on the meter, built or corrected in memory:
  # the one already linked to this intervention, or the same reading taken
  # apart that day, or a new one. Nil without hours or without a meter.
  # Before a replacement that came with a new meter, it is the old meter's.
  def meter_reading
    return unless hours && performed_on && equipment&.tracks_hours?

    old_meter = equipment.replacements.meter_reset.after(performed_on).reorder(Intervention.arel_table[:performed_on].asc).first
    readings = old_meter ? old_meter.retired_readings : equipment.hour_meter_readings
    reading = hour_meter_reading || readings.find_by(read_on: performed_on, hours: hours, intervention_id: nil) || HourMeterReading.new
    reading.assign_attributes(equipment: equipment, equipment_replacement: old_meter, read_on: performed_on, hours: hours)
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

    # The owner's own work has no provider and no labor to pay.
    def forget_professional_work
      self.provider_name = nil
      self.labor_cost_cents = nil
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

    def one_row_per_part
      kept = stock_movements.reject(&:marked_for_destruction?)
      errors.add(:stock_movements, :duplicate_part) if kept.map(&:part_id).uniq.size < kept.size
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

    def replacement_stays_on_its_equipment
      errors.add(:equipment, :replaced) if persisted? && replacement? && will_save_change_to_equipment_id?
    end

    # The replacement changed the equipment and its plans: deleting the entry
    # would not undo it, and would lose what was there before.
    def keep_replacement
      return unless replacement?

      errors.add(:base, :replacement_kept)
      throw :abort
    end

    # Its equipment or boat is destroyed, not the intervention by mistake: the
    # parts were really used and stay out of the stock. Their consumptions
    # become adjustments, so that the stock keeps adding up its movements.
    def keep_parts_used
      stock_movements.update_all(kind: StockMovement.kinds[:adjustment], intervention_id: nil, updated_at: Time.current)
      stock_movements.reset
    end

    # The new unit was installed on the corrected date.
    def date_replacement
      equipment.update!(installed_on: performed_on) if equipment.installed_on == performed_on_before_last_save
    end

    def date_stock_movements
      stock_movements.update_all(occurred_on: performed_on, updated_at: Time.current)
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
