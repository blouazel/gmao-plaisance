class Boats::EquipmentController < ApplicationController
  include BoatScoped
  include AttachmentParams

  before_action :set_equipment, only: %i[ show edit update destroy ]

  def show
  end

  def new
    @equipment = @boat.equipment.new(parent: parent_from_params)
  end

  # When the make and model typed are those of a product of the catalog
  # (engine, propeller) and the owner keeps "apply the plan" checked, its
  # manufacturer plans are copied too.
  def create
    @equipment = @boat.equipment.new(equipment_params)
    fitting = Equipment::CatalogFitting.new(@equipment, product_id: product_to_apply&.id)

    if fitting.save
      redirect_to fitting.product ? boat_equipment_path(@boat, @equipment) : @boat,
        notice: t(fitting.product ? ".success_with_plans" : ".success", name: @equipment.display_name, count: @equipment.maintenance_plans.size)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    @equipment.assign_attributes(equipment_params)
    fitting = Equipment::CatalogFitting.new(@equipment, product_id: product_to_apply&.id)

    if fitting.save
      redirect_to boat_equipment_path(@boat, @equipment),
        notice: fitting.product ? t(".success_with_plans", name: fitting.product.name, count: @equipment.maintenance_plans.size) : t(".success")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @equipment.destroy!
    redirect_to @boat, notice: t(".success", name: @equipment.display_name), status: :see_other
  end

  private
    def set_equipment
      @equipment = @boat.equipment.find(params[:id])
    end

    def product_to_apply
      return if @equipment.catalog_product_id || params.dig(:equipment, :apply_catalog_plan) != "1"

      Catalog::Product.matching(@equipment.brand, @equipment.model_ref)
    end

    def parent_from_params
      @boat.equipment.find_by(id: params[:parent_id]) if params[:parent_id]
    end

    # parent_id is checked against this boat's equipment: an id from another boat is ignored.
    def equipment_params
      attributes = params.expect(equipment: [ :name, :parent_id, :brand, :model_ref, :serial_number,
        :installed_on, :warranty_until, :tracks_hours, :side, :category, documents: [] ])
      attributes[:parent_id] = @boat.equipment.find(attributes[:parent_id]).id if attributes[:parent_id].present?
      keep_attachments(@equipment || @boat.equipment.new, attributes, many: :documents)
    end
end
