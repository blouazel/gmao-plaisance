# A part of the stock a plan expects to use ("1 filtre à huile", "5 L
# d'huile"). The quantity is consumed when the task is closed, unless the
# intervention says otherwise.
#
# A part that is not in the stock yet is created with the plan's part: leave
# part_id blank and give new_part_name and new_part_unit.
class PlanPart < ApplicationRecord
  include WholeQuantity

  belongs_to :maintenance_plan
  belongs_to :part
  belongs_to :catalog_plan_part, class_name: "Catalog::PlanPart", optional: true, inverse_of: :copies

  attribute :new_part_name, :string
  attribute :new_part_unit, :string

  delegate :name, :unit, to: :part, allow_nil: true

  before_validation :build_new_part, if: -> { part.nil? && new_part_name.present? }

  validates :quantity, presence: true, numericality: { greater_than: 0, less_than: 100_000_000 }
  validates_whole_quantity :quantity, if: -> { part&.piece? }
  validates :part_id, uniqueness: { scope: :maintenance_plan_id }, if: :part_id
  validate :part_usable_on_the_boat

  private
    def boat = maintenance_plan&.equipment&.boat

    # An existing part of the same name is reused rather than duplicated.
    def build_new_part
      return unless boat

      name = new_part_name.squish
      self.part = boat.user.parts.usable_on(boat).where("lower(name) = ?", name.downcase).order(:boat_id).first ||
        boat.user.parts.new(name: name, unit: new_part_unit.presence || :piece)
    end

    def part_usable_on_the_boat
      return unless part && boat

      errors.add(:part, :invalid) unless part.user_id == boat.user_id && (part.boat_id.nil? || part.boat_id == boat.id)
    end
end
