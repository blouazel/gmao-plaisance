class Boats::EquipmentController < ApplicationController
  include BoatScoped
  include AttachmentParams

  before_action :set_equipment, only: %i[ show edit update destroy ]

  def show
  end

  def new
    @equipment = @boat.equipment.new(parent: parent_from_params)
  end

  # With a product of the catalog (engine, propeller), its manufacturer plans are copied too.
  def create
    @equipment = @boat.equipment.new(equipment_params)
    fitting = Equipment::CatalogFitting.new(@equipment, product_id: params.dig(:equipment, :catalog_product_id))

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
    if @equipment.update(equipment_params)
      redirect_to boat_equipment_path(@boat, @equipment), notice: t(".success")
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
