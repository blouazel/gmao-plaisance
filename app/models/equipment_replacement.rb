# The trace of a replacement in the log (see Equipment::Replacement): the
# unit that was there before, and the one that took its place. Its
# intervention carries the date, who did it, the cost and the invoices.
#
# When the new unit came with a new hour meter, the readings of the old one
# are kept here (retired_readings) and no longer count for the equipment.
class EquipmentReplacement < ApplicationRecord
  belongs_to :equipment
  belongs_to :intervention, inverse_of: :equipment_replacement
  belongs_to :previous_catalog_product, class_name: "Catalog::Product", optional: true
  has_many :retired_readings, -> { chronological }, class_name: "HourMeterReading", dependent: :delete_all, inverse_of: :equipment_replacement

  scope :newest_first, -> { joins(:intervention).order(Intervention.arel_table[:performed_on].desc, id: :desc) }
  scope :meter_reset, -> { where.not(previous_hours: nil) }
  # Replacements made after +date+: the meter of that day is the one they retired.
  scope :after, ->(date) { joins(:intervention).where(interventions: { performed_on: date.next_day.. }) }

  def replaced_on = intervention.performed_on

  def meter_reset? = previous_hours.present?

  # "Lewmar 40 ST", or nil when nothing was known of it.
  def previous_make_and_model
    [ previous_brand, previous_model_ref ].compact.join(" ").presence
  end

  def make_and_model
    [ brand, model_ref ].compact.join(" ").presence
  end
end
