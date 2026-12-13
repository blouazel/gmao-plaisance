# One operation of an engine's manufacturer plan ("Vidange huile moteur,
# 250 h ou 12 mois"), with the parts it uses. Same triggers as an owner's
# MaintenancePlan: months and/or hours, or a season.
class Catalog::MaintenancePlan < ApplicationRecord
  belongs_to :engine_model, inverse_of: :maintenance_plans
  has_many :plan_parts, -> { order(:id) }, dependent: :destroy, inverse_of: :maintenance_plan
  has_many :copies, class_name: "::MaintenancePlan", foreign_key: :catalog_maintenance_plan_id,
    dependent: :nullify, inverse_of: :catalog_maintenance_plan

  enum :season, ::MaintenancePlan.seasons, validate: { allow_nil: true }

  validates :key, presence: true, uniqueness: { scope: :engine_model_id }
  validates :title, presence: true, length: { maximum: 100 }
  validates :interval_months, numericality: { only_integer: true, in: 1..240 }, allow_nil: true
  validates :interval_hours, numericality: { only_integer: true, in: 1..100_000 }, allow_nil: true
  validate :one_trigger

  # See Catalog::EngineModel.load_file.
  def load_parts(items, quantities: {})
    kept = items.filter_map do |item|
      quantity = item.fetch(:quantity)
      quantity = quantities[quantity.to_sym] if quantity.is_a?(String)
      next unless quantity

      part = plan_parts.find_or_initialize_by(name: item.fetch(:name).gsub("%{model}", engine_model.name))
      part.update!(reference: item[:reference], unit: item.fetch(:unit, "piece"), quantity: quantity)
      part.id
    end
    plan_parts.where.not(id: kept).delete_all
  end

  private
    def one_trigger
      if season.present?
        errors.add(:season, :exclusive) if interval_months || interval_hours
      elsif interval_months.nil? && interval_hours.nil?
        errors.add(:base, :no_trigger)
      end
    end
end
