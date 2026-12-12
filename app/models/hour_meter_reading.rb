# One reading of an hour meter. Readings never go backwards: a value cannot be
# lower than an earlier reading (same day included: it was entered before),
# nor higher than a reading dated later.
class HourMeterReading < ApplicationRecord
  belongs_to :equipment
  # Set when the reading comes from an intervention's hours.
  belongs_to :intervention, optional: true

  scope :chronological, -> { order(:read_on, :hours, :id) }

  validates :read_on, presence: true
  validates :hours, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: 1_000_000 }
  validate :equipment_tracks_hours
  validate :read_on_not_in_future
  validate :hours_in_sequence

  # 1248 => "1 248 h"
  def self.format_hours(hours)
    return if hours.nil?

    I18n.t("units.hours", value: ActiveSupport::NumberHelper.number_to_delimited(hours, locale: I18n.locale))
  end

  # Saves while holding a lock on the equipment, so that two concurrent
  # readings cannot both pass the sequence check.
  def save_in_sequence
    equipment.with_lock { save }
  end

  def previous_reading
    siblings.where(read_on: ..read_on).chronological.last
  end

  def next_reading
    siblings.where(read_on: read_on.next_day..).chronological.first
  end

  private
    def siblings
      equipment.hour_meter_readings.unscope(:order).where.not(id: id)
    end

    def equipment_tracks_hours
      errors.add(:equipment, :no_hour_meter) if equipment && !equipment.tracks_hours?
    end

    def read_on_not_in_future
      today = equipment&.boat&.user&.today || Date.current
      errors.add(:read_on, :in_future) if read_on && read_on > today
    end

    def hours_in_sequence
      return if equipment.nil? || read_on.nil? || hours.nil? || errors.include?(:hours)

      if (previous = previous_reading) && hours < previous.hours
        errors.add(:hours, :below_previous, hours: self.class.format_hours(previous.hours), read_on: I18n.l(previous.read_on))
      elsif (following = next_reading) && hours > following.hours
        errors.add(:hours, :above_next, hours: self.class.format_hours(following.hours), read_on: I18n.l(following.read_on))
      end
    end
end
