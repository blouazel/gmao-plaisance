class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :boats, -> { order(:name) }, dependent: :destroy
  has_many :maintenance_tasks, through: :boats
  # After the boats: their interventions give back what they used first.
  has_many :parts, -> { alphabetical }, dependent: :destroy

  # Theme of the interface: auto follows the device (prefers-color-scheme).
  enum :theme, { auto: 0, light: 1, dark: 2 }, prefix: true, default: :auto, validate: true

  normalizes :email_address, with: ->(email) { email.strip.downcase }
  normalizes :reminder_days, with: ->(days) { Array(days).compact_blank.map(&:to_i).uniq.sort.reverse }

  validates :email_address, presence: true, uniqueness: true,
    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :hours_threshold_pct, numericality: { only_integer: true, in: 1..100 }
  validate :time_zone_exists
  validate :reminder_days_are_positive

  # Default first reminder delay, when none is set.
  DUE_SOON_DAYS = 30
  # Reminders and the weekly digest go from this hour, in the account's time zone.
  REMINDER_HOUR = 7

  def today
    Time.current.in_time_zone(time_zone).to_date
  end

  # Whether the reminders can go out at +now+: from 7 am, the account's time.
  def reminder_time?(now = Time.current)
    now.in_time_zone(time_zone).hour >= REMINDER_HOUR
  end

  # A task due within this many days is "due soon": the first reminder delay.
  def due_soon_days
    reminder_days.max || DUE_SOON_DAYS
  end

  # Deletes the account and everything in it, once its password is confirmed.
  # Returns false, with an error on :password, when the password is wrong.
  def destroy_with_password(password)
    if authenticate(password.to_s)
      destroy!
    else
      errors.delete(:password)
      errors.add(:password, :incorrect)
      false
    end
  end

  private
    def time_zone_exists
      errors.add(:time_zone, :inclusion) unless ActiveSupport::TimeZone[time_zone.to_s]
    end

    def reminder_days_are_positive
      errors.add(:reminder_days, :invalid) unless reminder_days.all? { |day| day.between?(1, 365) }
    end
end
