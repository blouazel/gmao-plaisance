# A spare part kept for an equipment: the fuel filter of the engine, the
# impeller of its raw water pump, pawls for a winch. Unlike a plan's part, it
# says nothing of when the part is used: only what to have on hand for it.
#
# A part that is not in the stock yet is created with the link: leave part_id
# blank and give new_part_name and new_part_unit.
class EquipmentPart < ApplicationRecord
  belongs_to :equipment
  belongs_to :part

  attribute :new_part_name, :string
  attribute :new_part_unit, :string

  delegate :name, to: :part, allow_nil: true

  before_validation :build_new_part, if: -> { part.nil? && new_part_name.present? }

  validates :part_id, uniqueness: { scope: :equipment_id }, if: :part_id
  validate :part_usable_on_the_boat

  private
    def boat = equipment&.boat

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
