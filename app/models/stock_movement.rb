# What came in or went out of the stock of a part: a purchase (positive), a
# consumption by an intervention (negative), or an adjustment after an
# inventory (either sign). The part's quantity_on_hand follows each movement
# in the same transaction.
#
# A consumption is entered as a positive quantity used (#used_quantity) and
# stored negative.
class StockMovement < ApplicationRecord
  include WholeQuantity

  belongs_to :part, inverse_of: :stock_movements
  belongs_to :intervention, optional: true

  enum :kind, { purchase: 0, consumption: 1, adjustment: 2 }, validate: true

  scope :newest_first, -> { order(occurred_on: :desc, id: :desc) }
  scope :manual, -> { where.not(kind: :consumption) }

  # An inventory: the quantity found in stock. The adjustment recorded is the
  # difference with what the stock said (lock the part around the save).
  attribute :counted_quantity, :decimal

  before_validation :follow_intervention, if: :intervention
  before_validation :adjust_to_count, if: -> { adjustment? && counted_quantity && new_record? }

  validates :quantity, presence: true, numericality: { other_than: 0, greater_than: -100_000_000, less_than: 100_000_000 }
  validates :quantity, numericality: { greater_than: 0 }, if: :purchase?
  validates :occurred_on, presence: true
  validates :counted_quantity, numericality: { greater_than_or_equal_to: 0, less_than: 100_000_000 }, allow_nil: true
  validates_whole_quantity :quantity, :counted_quantity, if: -> { part&.piece? }
  validate :counted_quantity_changes_the_stock
  validate :occurred_on_not_in_future
  validates :intervention, presence: true, if: :consumption?
  validates :intervention, absence: true, unless: :consumption?
  validate :part_usable_on_the_boat, if: :intervention

  after_create { move_stock(quantity) }
  after_update :follow_quantity_change, if: -> { saved_change_to_quantity? || saved_change_to_part_id? }
  after_destroy { move_stock(-quantity) }

  # Quantity used by a consumption, positive. Emptied or set to 0 on an
  # existing one, the consumption is removed with the intervention's next save.
  def used_quantity = quantity&.-@

  def used_quantity=(value)
    used = value.to_s.tr(",", ".").presence&.to_d
    if used.nil? || used.zero?
      mark_for_destruction if persisted?
    else
      self.quantity = -used
    end
  end

  # Signed quantity of a nested consumption row, ignored when blank.
  def self.blank_consumption?(attributes)
    attributes["id"].blank? && (attributes["part_id"].blank? || attributes["used_quantity"].to_s.tr(",", ".").to_d <= 0)
  end

  private
    def follow_intervention
      self.kind = :consumption
      self.occurred_on = intervention.performed_on
    end

    def adjust_to_count
      self.quantity = counted_quantity - part.quantity_on_hand if part
    end

    def counted_quantity_changes_the_stock
      return unless adjustment? && counted_quantity && new_record?

      errors.delete(:quantity)
      errors.add(:counted_quantity, :same_as_stock) if quantity&.zero?
    end

    def occurred_on_not_in_future
      today = part&.user&.today || Date.current
      errors.add(:occurred_on, :in_future) if occurred_on && occurred_on > today
    end

    def part_usable_on_the_boat
      boat = intervention.boat or return
      return unless part

      errors.add(:part, :invalid) unless part.user_id == boat.user_id && (part.boat_id.nil? || part.boat_id == boat.id)
    end

    def follow_quantity_change
      if saved_change_to_part_id?
        Part.update_counters(part_id_before_last_save, quantity_on_hand: -quantity_before_last_save)
        move_stock(quantity)
      else
        move_stock(quantity - quantity_before_last_save)
      end
    end

    # Atomic in SQL: two movements recorded at once both count.
    def move_stock(delta)
      Part.update_counters(part_id, quantity_on_hand: delta)
      part.quantity_on_hand += delta if part && !part.destroyed?
      part&.clear_attribute_changes([ :quantity_on_hand ])
    end
end
