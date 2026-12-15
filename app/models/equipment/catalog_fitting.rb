# Saves an equipment and, when a product of the catalog (engine,
# propeller) is chosen, copies the manufacturer's maintenance plans and their
# parts, in a single transaction (see Equipment::PlanCopy).
#
#   Equipment::CatalogFitting.new(equipment, product_id: 3).save # => true
class Equipment::CatalogFitting
  attr_reader :equipment, :product

  delegate :errors, to: :equipment

  def initialize(equipment, product_id: nil)
    @equipment = equipment
    @product = Catalog::Product.find_by(id: product_id) if product_id.present?
  end

  def save
    assign_product if product
    return false if equipment.invalid?

    ApplicationRecord.transaction do
      equipment.save!
      Equipment::PlanCopy.new(equipment).copy(product.maintenance_plans.includes(:plan_parts)) if product
    end
    true
  end

  def save!
    save || raise(ActiveRecord::RecordInvalid, equipment)
  end

  private
    def assign_product
      equipment.assign_attributes(
        catalog_product: product, brand: product.brand, model_ref: product.model_ref
      )
      equipment.name = I18n.t("equipment.catalog_fitting.default_name.#{product.kind}") if equipment.name.blank?
    end
end
