# A part an engine's manufacturer plan uses ("1 filtre à huile", "2,8 L
# d'huile moteur"). Copied as a part of the owner's stock, matched on its
# reference or its name so that two engines of the same family share it.
class Catalog::PlanPart < ApplicationRecord
  include WholeQuantity

  belongs_to :maintenance_plan, inverse_of: :plan_parts
  has_many :copies, class_name: "::PlanPart", foreign_key: :catalog_plan_part_id,
    dependent: :nullify, inverse_of: :catalog_plan_part

  enum :unit, ::Part.units, validate: true

  validates :name, presence: true, length: { maximum: 100 }, uniqueness: { scope: :maintenance_plan_id }
  validates :reference, length: { maximum: 100 }
  validates :quantity, numericality: { greater_than: 0, less_than: 100_000_000 }
  validates_whole_quantity :quantity, if: :piece?
end
