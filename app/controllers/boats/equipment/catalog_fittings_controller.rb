# Links an equipment already on board (an engine or a propeller created from
# a boat template, or by hand) to a product of the catalog of its kind, and
# copies its manufacturer plans.
class Boats::Equipment::CatalogFittingsController < ApplicationController
  include BoatScoped
  include EquipmentScoped

  def create
    product = Catalog::Product.where(kind: @equipment.catalog_kind).find_by(id: params.dig(:catalog_fitting, :product_id))
    fitting = Equipment::CatalogFitting.new(@equipment, product_id: product&.id)

    if product.nil? || !@equipment.catalog_fittable?
      redirect_to boat_equipment_path(@boat, @equipment), alert: t(".no_product")
    elsif fitting.save
      redirect_to boat_equipment_path(@boat, @equipment),
        notice: t(".success", name: product.name, count: @equipment.maintenance_plans.count)
    else
      redirect_to boat_equipment_path(@boat, @equipment), alert: @equipment.errors.full_messages.to_sentence
    end
  end
end
