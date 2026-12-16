# A recurring operation on a piece of equipment ("Vidange huile moteur"):
# every N months or years, every N hours (the first reached wins), or once a
# season. The calendar interval is stored in months: "every 3 years" is 36.
#
# An active plan always has exactly one open task. It is opened when the plan
# is created (or reactivated), then by MaintenanceTask::Completion each time
# the open one is closed.
class MaintenancePlan < ApplicationRecord
  belongs_to :equipment
  belongs_to :catalog_maintenance_plan, class_name: "Catalog::MaintenancePlan", optional: true, inverse_of: :copies
  has_one :boat, through: :equipment
  has_many :plan_parts, -> { order(:id) }, dependent: :destroy
  has_many :maintenance_tasks, dependent: :destroy
  has_one :open_task, -> { open }, class_name: "MaintenanceTask", inverse_of: :maintenance_plan

  enum :season, { wintering: 0, recommissioning: 1 }, validate: { allow_nil: true }

  # "Dernière intervention connue", entered when the plan is created.
  attribute :last_done_on, :date
  attribute :last_done_hours, :integer

  # The form enters the calendar interval as a count and a unit ("3 années").
  INTERVAL_UNITS = { "months" => 1, "years" => 12 }.freeze
  attribute :interval_count, :integer
  attribute :interval_unit, :string

  scope :active, -> { where(active: true) }

  normalizes :title, with: ->(value) { value.squish.presence }
  normalizes :instructions, with: ->(value) { value.strip.presence }

  validates :title, presence: true, length: { maximum: 100 }
  validates :interval_months, numericality: { only_integer: true, in: 1..240 }, allow_nil: true, unless: :interval_in_unit?
  validates :interval_unit, inclusion: { in: INTERVAL_UNITS.keys }, if: :interval_in_unit?
  validates :interval_count, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: :max_interval_count },
    allow_nil: true, if: :interval_in_unit?
  validates :interval_hours, numericality: { only_integer: true, in: 1..100_000 }, allow_nil: true
  validates :last_done_hours, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  before_validation :convert_interval_to_months, if: :interval_in_unit?
  validate :one_trigger
  validate :hours_need_an_hour_meter
  validate :last_done_on_not_in_future, on: :create

  after_create :open_first_task, if: :active?
  after_update :follow_activation, if: :saved_change_to_active?
  after_update :reschedule_open_task, if: -> { active? && !saved_change_to_active? && schedule_changed? }

  def seasonal? = season.present?

  def interval_count=(value)
    @interval_in_unit = true
    super
  end

  def interval_unit=(value)
    @interval_in_unit = true
    super
  end

  # Years from two whole years on (36 is "3 années"), months otherwise
  # (12 stays "12 mois", as most owners count an annual service).
  def self.interval_unit_for(months)
    months && months >= 24 && (months % 12).zero? ? "years" : "months"
  end

  def interval_unit
    return super if interval_in_unit?

    self.class.interval_unit_for(interval_months)
  end

  def interval_count
    return super if interval_in_unit?

    interval_months && interval_months / INTERVAL_UNITS.fetch(interval_unit)
  end

  # Due date and hours of the task that follows an operation done on
  # +performed_on+ at +hours+ (engine hours, nil when not read).
  def next_due_after(performed_on:, hours: nil)
    {
      due_on:    next_due_date(performed_on),
      due_hours: interval_hours && hours && hours + interval_hours
    }
  end

  # Attributes of the open task counted from +baseline_on+ and
  # +baseline_hours+ (the last operation, or the installation). Without a
  # date, a calendar plan counts from today and a seasonal one waits for the
  # next season; without hours, an hour-based plan counts from 0 h.
  def schedule_from(baseline_on:, baseline_hours:)
    baseline_on ||= today unless seasonal?
    baseline_hours ||= 0 if interval_hours
    due = next_due_after(performed_on: baseline_on, hours: baseline_hours)
    due[:due_on] ||= equipment.boat.season_date_on_or_after(season, today) if seasonal?

    { title: title, baseline_on: baseline_on, baseline_hours: baseline_hours, **due }
  end

  private
    def next_due_date(from)
      return from && equipment.boat.next_season_date(season, after: from) if seasonal?

      interval_months && from&.advance(months: interval_months)
    end

    def open_first_task
      open_task_from(last_done_on || (equipment.installed_on unless seasonal?), last_done_hours)
    end

    def open_task_from(baseline_on, baseline_hours)
      maintenance_tasks.create!(schedule_from(baseline_on: baseline_on, baseline_hours: baseline_hours)
        .merge(boat: equipment.boat, equipment: equipment, kind: :preventive))
    end

    # Deactivating cancels the open task. Reactivating opens a new one, counted
    # from the latest baseline: the one of the task that was cancelled.
    def follow_activation
      current = maintenance_tasks.open.first
      if !active?
        current&.cancelled!
      elsif current.nil?
        previous = maintenance_tasks.order(MaintenanceTask.arel_table[:baseline_on].desc.nulls_last).first
        previous ? open_task_from(previous.baseline_on, previous.baseline_hours) : open_first_task
      end
    end

    # The plan changed (title, interval, season): the open task follows,
    # counted from the same baseline.
    def reschedule_open_task
      maintenance_tasks.open.first&.reschedule
    end

    def schedule_changed?
      saved_change_to_title? || saved_change_to_interval_months? || saved_change_to_interval_hours? || saved_change_to_season?
    end

    def today = equipment.boat.user.today

    def interval_in_unit? = @interval_in_unit

    def max_interval_count = 240 / INTERVAL_UNITS.fetch(interval_unit, 1)

    def convert_interval_to_months
      factor = INTERVAL_UNITS[interval_unit]
      self.interval_months = interval_count && factor && interval_count * factor
    end

    def one_trigger
      if seasonal?
        errors.add(:season, :exclusive) if interval_months || interval_hours
      elsif interval_months.nil? && interval_hours.nil?
        errors.add(:base, :no_trigger)
      end
    end

    def hours_need_an_hour_meter
      errors.add(:interval_hours, :no_hour_meter) if interval_hours && equipment && !equipment.tracks_hours?
    end

    def last_done_on_not_in_future
      errors.add(:last_done_on, :in_future) if last_done_on && equipment && last_done_on > today
    end
end
