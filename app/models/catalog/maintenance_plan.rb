# One operation of a product's manufacturer plan ("Vidange huile moteur,
# 250 h ou 12 mois"), with the parts it uses, or of an item of a boat
# template ("Révision du radeau de survie", tous les 3 ans). Same triggers as
# an owner's MaintenancePlan: months and/or hours, or a season.
class Catalog::MaintenancePlan < ApplicationRecord
  belongs_to :product, optional: true, inverse_of: :maintenance_plans
  belongs_to :equipment_model, optional: true, inverse_of: :maintenance_plans
  has_many :plan_parts, -> { order(:id) }, dependent: :destroy, inverse_of: :maintenance_plan
  has_many :copies, class_name: "::MaintenancePlan", foreign_key: :catalog_maintenance_plan_id,
    dependent: :nullify, inverse_of: :catalog_maintenance_plan

  enum :season, ::MaintenancePlan.seasons, validate: { allow_nil: true }

  validates :key, presence: true, uniqueness: { scope: %i[product_id equipment_model_id] }
  validates :title, presence: true, length: { maximum: 100 }
  validates :interval_months, numericality: { only_integer: true, in: 1..240 }, allow_nil: true
  validates :interval_hours, numericality: { only_integer: true, in: 1..100_000 }, allow_nil: true
  validate :one_trigger
  validate :one_owner

  # Creates or updates the plans of +owner+ (a product or a template item)
  # from their seed +items+, matched on their key; the plans no longer listed
  # are removed. Returns the plans created, not the ones updated.
  # "%{model}" in a title or a part name becomes the owner's name.
  def self.load_list(owner, items, quantities: {})
    created = []
    kept = items.each_with_index.map do |item, index|
      plan = owner.maintenance_plans.find_or_initialize_by(key: item.fetch(:key))
      created << plan if plan.new_record?
      plan.update!(
        position: index, title: item.fetch(:title).gsub("%{model}", owner.name), instructions: item[:instructions],
        interval_months: item[:interval_months], interval_hours: item[:interval_hours], season: item[:season]
      )
      plan.load_parts(item.fetch(:parts, []), quantities: quantities)
      plan.id
    end
    owner.maintenance_plans.where.not(id: kept).destroy_all
    created
  end

  # The product or the template item the plan belongs to.
  def owner = product || equipment_model

  # See Catalog::Product.load_file.
  def load_parts(items, quantities: {})
    kept = items.filter_map do |item|
      quantity = item.fetch(:quantity)
      quantity = quantities[quantity.to_sym] if quantity.is_a?(String)
      next unless quantity

      part = plan_parts.find_or_initialize_by(name: item.fetch(:name).gsub("%{model}", owner.name))
      part.update!(reference: item[:reference], unit: item.fetch(:unit, "piece"), quantity: quantity)
      part.id
    end
    plan_parts.where.not(id: kept).delete_all
  end

  private
    def one_owner
      errors.add(:base, :one_owner) unless [ product_id || product, equipment_model_id || equipment_model ].one?
    end

    def one_trigger
      if season.present?
        errors.add(:season, :exclusive) if interval_months || interval_hours
      elsif interval_months.nil? && interval_hours.nil?
        errors.add(:base, :no_trigger)
      end
    end
end
