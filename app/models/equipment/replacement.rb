# Replaces the unit fitted as an equipment by another one (a winch by
# another model, an engine by a new one), in a single transaction:
#
# - an intervention enters the log, with the cost and the invoices, and an
#   EquipmentReplacement keeps the make, model and serial number that were
#   there before: the earlier history still reads as the old unit's;
# - the equipment takes the new make, model, serial number and warranty, and
#   is installed on the day of the replacement;
# - the plans kept start again from that day (and from the new meter's hours);
#   the others are deactivated, and the parts that only they used are listed
#   (#orphaned_parts) for the owner to clear from the stock if they wish;
# - the manufacturer plans of the new model are copied when it is in the
#   catalog and the owner asks for them;
# - when the new meter shows fewer hours than the old one's last reading, the
#   old readings are kept by the replacement and a new sequence starts.
#
# Sub-equipment, corrective tasks and documents stay with the equipment.
#
#   replacement = Equipment::Replacement.new(winch, replaced_on: Date.current, brand: "Harken", model_ref: "46")
#   replacement.save # => true, replacement.intervention, replacement.record
class Equipment::Replacement
  include ActiveModel::Model
  include ActiveModel::Attributes

  INTERVENTION_ATTRIBUTES = %i[ performed_by provider_name labor_cost equipment_price notes photos invoices ].freeze

  attribute :replaced_on, :date
  attribute :brand, :string
  attribute :model_ref, :string
  attribute :serial_number, :string
  attribute :warranty_until, :date
  # The new meter's hours that day.
  attribute :hours, :integer
  attribute :apply_catalog_plan, :boolean, default: false
  attr_reader :equipment, :intervention, :record, :orphaned_parts
  attr_writer :kept_plan_ids

  delegate :performed_by, :provider_name, :labor_cost, :equipment_price, :notes, to: :intervention

  validates :replaced_on, presence: true
  validates :hours, presence: true, if: -> { equipment.tracks_hours? }
  validates :hours, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: 1_000_000 }, allow_nil: true
  validates :brand, :model_ref, :serial_number, length: { maximum: 100 }
  validate :new_unit_named
  validate :after_installation
  validate :intervention_valid

  def self.model_name = ActiveModel::Name.new(self, nil, "Replacement")

  def initialize(equipment, attributes = {})
    @equipment = equipment
    attributes = attributes.to_h.symbolize_keys
    intervention_attributes = attributes.extract!(*INTERVENTION_ATTRIBUTES)
    super(attributes)
    self.replaced_on ||= equipment.boat.user.today
    @intervention = equipment.boat.interventions.new(intervention_attributes.merge(equipment: equipment))
    @orphaned_parts = []
  end

  %i[ brand model_ref serial_number ].each do |name|
    define_method(:"#{name}=") { |value| super(value.to_s.squish.presence) }
  end

  # Active plans the owner can keep or leave; all are kept unless told otherwise.
  def plans
    @plans ||= equipment.maintenance_plans.active.to_a
  end

  def kept_plan_ids
    @kept_plan_ids.nil? ? plans.map(&:id) : Array(@kept_plan_ids).compact_blank.map(&:to_i)
  end

  # The product of the catalog matching the new make and model, if any.
  def catalog_match = Catalog::Product.matching(brand, model_ref)

  # The new meter starts below the old one's last reading: a new sequence.
  def meter_reset?
    equipment.tracks_hours? && hours.present? && previous_reading.present? && hours < previous_reading.hours
  end

  def save
    return false if invalid?

    ApplicationRecord.transaction do
      equipment.lock!
      @record = equipment.replacements.new(intervention: intervention, **previous_unit, brand: brand, model_ref: model_ref,
        serial_number: serial_number, previous_hours: (previous_reading.hours if meter_reset?))
      previous = previous_reading if meter_reset?
      intervention.save!
      record.save!
      equipment.hour_meter_readings.where(read_on: ..previous.read_on).update_all(equipment_replacement_id: record.id) if previous
      intervention.update!(hours: hours) if hours
      fit_new_unit
      restart_plans
    end
    true
  rescue ActiveRecord::RecordInvalid => error
    error.record.errors.each { |item| errors.add(:base, item.full_message) }
    @record = nil
    false
  end

  def save!
    save || raise(ActiveRecord::RecordInvalid, intervention)
  end

  private
    def boat = equipment.boat

    def previous_reading
      return @previous_reading if defined?(@previous_reading)

      @previous_reading = equipment.hour_meter_readings.where(read_on: ..replaced_on).first if replaced_on
    end

    def previous_unit
      {
        previous_brand: equipment.brand_in_database, previous_model_ref: equipment.model_ref_in_database,
        previous_serial_number: equipment.serial_number_in_database, previous_installed_on: equipment.installed_on_in_database,
        previous_catalog_product_id: equipment.catalog_product_id_in_database
      }
    end

    def title
      new_unit = [ brand, model_ref ].compact.join(" ").presence || serial_number
      previous = equipment.make_and_model
      key = previous && previous != new_unit ? "from_to" : "by"
      I18n.t("equipment.replacement.title.#{key}", previous: previous, new_unit: new_unit).truncate(100)
    end

    def product
      return @product if defined?(@product)

      match = catalog_match
      @product = apply_catalog_plan || match&.id == equipment.catalog_product_id_in_database ? match : nil
    end

    def fit_new_unit
      equipment.update!(brand: brand, model_ref: model_ref, serial_number: serial_number, installed_on: replaced_on,
        warranty_until: warranty_until, catalog_product: product)
      return unless product && apply_catalog_plan

      Equipment::PlanCopy.new(equipment, last_done_on: replaced_on, last_done_hours: hours).copy(product.maintenance_plans.includes(:plan_parts))
    end

    # Kept plans count from the new unit; the others stop.
    def restart_plans
      left = []
      plans.each do |plan|
        if kept_plan_ids.include?(plan.id)
          plan.open_task&.update!(plan.schedule_from(baseline_on: replaced_on, baseline_hours: hours))
        else
          plan.update!(active: false)
          left << plan
        end
      end
      @orphaned_parts = Part.where(id: PlanPart.where(maintenance_plan: left).select(:part_id))
        .where.not(id: PlanPart.joins(:maintenance_plan).merge(MaintenancePlan.active).select(:part_id)).alphabetical.to_a
    end

    def new_unit_named
      errors.add(:model_ref, :blank) if [ brand, model_ref, serial_number ].all?(&:blank?)
    end

    def after_installation
      return unless replaced_on

      last = equipment.replacements.first&.replaced_on
      if (since = [ equipment.installed_on_in_database, last ].compact.max) && replaced_on < since
        errors.add(:replaced_on, :before_installation, date: I18n.l(since))
      end
    end

    # Date, cost, who did it, files: the log's own checks (the hours are checked when saved).
    def intervention_valid
      intervention.assign_attributes(title: title, performed_on: replaced_on)
      return if intervention.valid?

      intervention.errors.each do |error|
        error.attribute == :performed_on ? errors.import(error, attribute: :replaced_on) : errors.import(error)
      end
    end
end
