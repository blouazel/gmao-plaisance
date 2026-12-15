# One item of a boat template's equipment tree. Top-level items are the
# systems (Propulsion, Gréement dormant…) and carry the category; their
# descendants inherit it once copied. An item may carry the plans every boat
# needs for it ("Révision du radeau de survie", every three years), copied
# with it.
class Catalog::EquipmentModel < ApplicationRecord
  belongs_to :boat_model, inverse_of: :equipment_models
  belongs_to :parent, class_name: "Catalog::EquipmentModel", optional: true, inverse_of: :children
  has_many :children, -> { order(:position, :id) }, class_name: "Catalog::EquipmentModel",
    foreign_key: :parent_id, dependent: :destroy, inverse_of: :parent
  has_many :equipment, foreign_key: :catalog_equipment_model_id, dependent: :nullify, inverse_of: :catalog_equipment_model
  has_many :maintenance_plans, -> { order(:position, :id) }, class_name: "Catalog::MaintenancePlan",
    dependent: :destroy, inverse_of: :equipment_model

  enum :category, Equipment.categories, prefix: true, validate: { allow_nil: true }

  validates :key, presence: true, uniqueness: { scope: :boat_model_id }
  validates :name, presence: true, length: { maximum: 100 }
  validates :category, presence: true, if: -> { parent_id.nil? }
  validate :parent_in_same_model

  # Creates or updates the item's plans from their seed +items+. A plan new to
  # the catalog also reaches the equipment already copied from the item, on
  # every boat: an owner whose boat has a life raft gets its service plan
  # when the catalog adds it. Loading again copies nothing more, and a copy
  # the owner deleted is not brought back.
  def load_plans(items)
    created = Catalog::MaintenancePlan.load_list(self, items)
    return if created.empty?

    equipment.includes(:maintenance_plans, boat: :user).find_each do |copy|
      Equipment::PlanCopy.new(copy).copy(created)
    end
  end

  private
    def parent_in_same_model
      errors.add(:parent, :invalid) if parent && parent.boat_model_id != boat_model_id
    end
end
