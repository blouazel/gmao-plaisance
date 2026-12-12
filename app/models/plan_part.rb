# A part a plan expects to use ("1 filtre à huile", "5 L d'huile").
# Linked to the stock at step 4.
class PlanPart < ApplicationRecord
  belongs_to :maintenance_plan

  enum :unit, { piece: 0, liter: 1 }, validate: true

  normalizes :name, with: ->(value) { value.squish.presence }

  validates :name, presence: true, length: { maximum: 100 }
  validates :quantity, presence: true, numericality: { greater_than: 0, less_than: 100_000_000 }
end
