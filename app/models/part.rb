# A spare part of the owner's stock: an oil filter, a belt, an anode, a liter
# of oil. Parts are not equipment: they are bought, kept and used up.
#
# The stock is shared by all the boats of the account unless the part belongs
# to one boat (a propeller that fits only her). quantity_on_hand is a cache of
# the sum of its stock movements, updated in the same transaction as each one
# (see StockMovement). It may go below zero when more was used than recorded.
class Part < ApplicationRecord
  include MoneyAttribute
  include WholeQuantity

  belongs_to :user
  belongs_to :boat, optional: true
  # A part used by an intervention stays in its history: it cannot be deleted.
  has_many :consumptions, -> { consumption }, class_name: "StockMovement", dependent: :restrict_with_error
  has_many :stock_movements, -> { newest_first }, dependent: :delete_all, inverse_of: :part
  has_many :plan_parts, dependent: :destroy
  has_many :maintenance_plans, through: :plan_parts
  # Equipment it is a spare part of.
  has_many :equipment_parts, dependent: :delete_all
  has_many :equipment, through: :equipment_parts

  enum :unit, { piece: 0, liter: 1 }, default: :piece, validate: true

  money_attribute :unit_price

  # Quantity to set when the part is created: recorded as an adjustment.
  attribute :initial_quantity, :decimal

  scope :alphabetical, -> { order(Arel.sql("lower(parts.name)"), :id) }
  # Common stock and the parts of +boat+: what an intervention on it can use.
  scope :usable_on, ->(boat) { where(boat_id: [ nil, boat.id ]) }
  scope :below_threshold, -> { where("parts.quantity_on_hand <= parts.reorder_threshold") }

  normalizes :name, :manufacturer, :reference, :location, with: ->(value) { value.squish.presence }
  # "www.example.com/filtre" pasted from the address bar becomes an https link.
  normalizes :supplier_url, with: ->(value) { value.strip.presence&.then { |url| url.match?(%r{\A[a-z][a-z0-9+.-]*://}i) ? url : "https://#{url}" } }

  validates :name, presence: true, length: { maximum: 100 }, uniqueness: { scope: %i[ user_id boat_id ], case_sensitive: false }
  validates :manufacturer, :reference, :location, length: { maximum: 100 }
  validates :supplier_url, length: { maximum: 2000 }
  validate :supplier_url_is_a_web_address, if: :supplier_url
  validates :reorder_threshold, numericality: { greater_than_or_equal_to: 0, less_than: 100_000_000 }, allow_nil: true
  validates :initial_quantity, numericality: { greater_than_or_equal_to: 0, less_than: 100_000_000 }, allow_nil: true
  validates_whole_quantity :reorder_threshold, :initial_quantity, if: :piece?
  validate :whole_quantities_before_counting_by_the_piece, if: -> { piece? && will_save_change_to_unit? }
  validate :boat_of_the_same_user
  validate :fits_its_equipment, if: -> { boat_id && will_save_change_to_boat_id? }

  after_create :record_initial_quantity, if: -> { initial_quantity&.positive? }

  def below_threshold? = reorder_threshold.present? && quantity_on_hand <= reorder_threshold

  def common? = boat_id.nil?

  # The site's name, shown instead of a long address: "www.uship.fr".
  def supplier_host = supplier_url && URI.parse(supplier_url).host

  private
    def supplier_url_is_a_web_address
      uri = URI.parse(supplier_url)
      errors.add(:supplier_url, :not_a_web_address) unless uri.is_a?(URI::HTTP) && uri.host.to_s.include?(".")
    rescue URI::InvalidURIError
      errors.add(:supplier_url, :not_a_web_address)
    end

    def boat_of_the_same_user
      errors.add(:boat, :invalid) if boat && boat.user_id != user_id
    end

    # A part kept for the equipment of a boat cannot become another boat's own.
    def fits_its_equipment
      errors.add(:boat, :used_elsewhere) if equipment.where.not(boat_id: boat_id).exists?
    end

    # Liters become pieces only once the stock and the plans hold whole ones.
    def whole_quantities_before_counting_by_the_piece
      fractions = [ quantity_on_hand, *plan_parts.pluck(:quantity) ].reject { |quantity| WholeQuantity.whole?(quantity) }
      errors.add(:unit, :fractional_quantities) if fractions.any?
    end

    def record_initial_quantity
      stock_movements.create!(kind: :adjustment, quantity: initial_quantity, occurred_on: user.today)
    end
end
