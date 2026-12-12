class Boat < ApplicationRecord
  belongs_to :user
  has_many :equipment, -> { order(:position, :name) }, dependent: :destroy, inverse_of: :boat
  has_many :root_equipment, -> { roots.order(:position, :name) }, class_name: "Equipment", inverse_of: :boat

  enum :kind, { sailboat: 0, motorboat: 1 }, validate: true

  normalizes :name, :builder, :model_label, :registration, :home_port, with: ->(value) { value.squish.presence }

  validates :name, presence: true, length: { maximum: 100 }
  validates :year, numericality: { only_integer: true, in: 1850..2200 }, allow_nil: true
  validates :length_m, numericality: { greater_than: 0, less_than: 1000 }, allow_nil: true

  # Equipment whose hours are tracked (engines, generator…), port before starboard.
  def hour_meters
    equipment.select(&:tracks_hours?).sort_by { |item| [ Equipment.sides.fetch(item.side, -1), item.position, item.name ] }
  end
end
