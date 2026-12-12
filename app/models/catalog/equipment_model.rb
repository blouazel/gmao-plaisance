# One item of a boat template's equipment tree. Top-level items are the
# systems (Propulsion, Gréement dormant…) and carry the category; their
# descendants inherit it once copied.
class Catalog::EquipmentModel < ApplicationRecord
  belongs_to :boat_model, inverse_of: :equipment_models
  belongs_to :parent, class_name: "Catalog::EquipmentModel", optional: true, inverse_of: :children
  has_many :children, -> { order(:position, :id) }, class_name: "Catalog::EquipmentModel",
    foreign_key: :parent_id, dependent: :destroy, inverse_of: :parent
  has_many :equipment, foreign_key: :catalog_equipment_model_id, dependent: :nullify, inverse_of: :catalog_equipment_model

  enum :category, Equipment.categories, prefix: true, validate: { allow_nil: true }

  validates :key, presence: true, uniqueness: { scope: :boat_model_id }
  validates :name, presence: true, length: { maximum: 100 }
  validates :category, presence: true, if: -> { parent_id.nil? }
  validate :parent_in_same_model

  private
    def parent_in_same_model
      errors.add(:parent, :invalid) if parent && parent.boat_model_id != boat_model_id
    end
end
