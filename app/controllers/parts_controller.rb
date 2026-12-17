# The spare parts stock: what is on hand, what to buy, and each part's
# movements. Parts are reached through Current.user.parts only.
class PartsController < ApplicationController
  before_action :set_part, only: %i[ show edit update destroy ]

  def index
    @boats = Current.user.boats.to_a
    @boat = @boats.find { |boat| boat.id.to_s == params[:boat_id] }
    parts = Current.user.parts.includes(:boat)
    parts = parts.usable_on(@boat) if @boat
    @parts = parts.to_a
    @shopping_list = Part::ShoppingList.new(Current.user, boat: @boat)
  end

  def show
    @movements = @part.stock_movements.includes(intervention: :boat).to_a
    @plan_parts = @part.plan_parts.includes(maintenance_plan: { equipment: :boat }).sort_by { |plan_part| plan_part.maintenance_plan.title }
    @shopping_entry = Part::ShoppingList.new(Current.user).entry_for(@part)
    @equipment_parts = @part.equipment_parts.includes(equipment: :boat)
      .sort_by { |link| [ link.equipment.boat.name, link.equipment.display_name ] }
    @boats = @part.boat_id ? Current.user.boats.where(id: @part.boat_id) : Current.user.boats
    @boats = @boats.includes(:equipment)
  end

  def new
    @part = Current.user.parts.new(boat_id: params[:boat_id].presence && boat_id_param(params[:boat_id]))
  end

  def create
    @part = Current.user.parts.new(part_params)

    if @part.save
      redirect_to part_path(@part), notice: t(".success", name: @part.name)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @part.update(part_params.except(:initial_quantity))
      redirect_to part_path(@part), notice: t(".success")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    if @part.destroy
      redirect_to parts_path, notice: t(".success", name: @part.name), status: :see_other
    else
      redirect_to edit_part_path(@part), alert: t(".used"), status: :see_other
    end
  end

  private
    def set_part
      @part = Current.user.parts.find(params[:id])
    end

    # boat_id is checked against the user's boats: an id from another account is a 404.
    def part_params
      attributes = params.expect(part: [ :name, :manufacturer, :reference, :unit, :unit_price, :location, :supplier_url, :boat_id, :reorder_threshold, :initial_quantity ])
      attributes[:boat_id] = boat_id_param(attributes[:boat_id]) if attributes.key?(:boat_id)
      attributes
    end

    def boat_id_param(id)
      Current.user.boats.find(id).id if id.present?
    end
end
