class Boat < ApplicationRecord
  # Only the day and month of a season date matter; the year is stored as 2000.
  SEASON_YEAR = 2000

  include AttachmentRules

  belongs_to :user
  belongs_to :catalog_boat_model, class_name: "Catalog::BoatModel", optional: true, inverse_of: :boats
  # Before the equipment: an intervention is destroyed with its files.
  has_many :interventions, -> { newest_first }, dependent: :destroy, inverse_of: :boat
  has_many :equipment, -> { in_tree_order }, dependent: :destroy, inverse_of: :boat
  has_many :root_equipment, -> { roots.in_tree_order }, class_name: "Equipment", inverse_of: :boat
  has_many :maintenance_tasks, dependent: :destroy
  # Parts that fit only this boat. After the equipment, whose plans use them.
  has_many :parts, dependent: :destroy
  has_one_attached :photo do |attachable|
    attachable.variant :cover, resize_to_fill: [ 960, 540 ], preprocessed: false
  end

  attachment_rules :photo, content_types: IMAGES
  removable_attachment :photo

  enum :kind, { sailboat: 0, motorboat: 1 }, validate: true

  normalizes :name, :builder, :model_label, :registration, :home_port, with: ->(value) { value.squish.presence }
  normalizes :wintering_on, :recommissioning_on, with: ->(date) { date.change(year: SEASON_YEAR) }

  validates :name, presence: true, length: { maximum: 100 }
  validates :year, numericality: { only_integer: true, in: 1850..2200 }, allow_nil: true
  validates :length_m, numericality: { greater_than: 0, less_than: 1000 }, allow_nil: true
  validates :wintering_on, :recommissioning_on, presence: true

  after_update :reschedule_seasonal_tasks, if: -> { saved_change_to_wintering_on? || saved_change_to_recommissioning_on? }

  # Equipment whose hours are tracked (engines, generator…), port before starboard.
  def hour_meters
    equipment.select(&:tracks_hours?).sort_by { |item| [ Equipment.sides.fetch(item.side, -1), item.position, item.name ] }
  end

  # Season date that follows a seasonal operation done on +date+. The
  # occurrence closest to +date+ is the one that was done (a wintering done on
  # 10 October or on 30 November is this year's), so the next one is a year later.
  def next_season_date(season, after:)
    candidates = [ -1, 0, 1 ].map { |offset| season_date_in(season, after.year + offset) }
    closest = candidates.min_by { |candidate| [ (candidate - after).abs, candidate ] }
    season_date_in(season, closest.year + 1)
  end

  # First occurrence of the season on or after +date+.
  def season_date_on_or_after(season, date)
    this_year = season_date_in(season, date.year)
    this_year >= date ? this_year : season_date_in(season, date.year + 1)
  end

  private
    # 29 February falls back to the 28th in a common year.
    def season_date_in(season, year)
      template = public_send("#{season}_on")
      Date.new(year, template.month, [ template.day, Time.days_in_month(template.month, year) ].min)
    end

    def reschedule_seasonal_tasks
      maintenance_tasks.open.joins(:maintenance_plan).merge(MaintenancePlan.where.not(season: nil)).each(&:reschedule)
    end
end
