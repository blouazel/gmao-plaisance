# Links a part of the stock to the equipment it is a spare part of, from the
# part's page. The equipment is reached through the user's boats only.
class Parts::EquipmentPartsController < ApplicationController
  before_action :set_part

  def create
    equipment = equipment_scope.find_by(id: params.dig(:equipment_part, :equipment_id))
    link = @part.equipment_parts.new(equipment: equipment)

    if equipment.nil?
      redirect_to back_to_part, alert: t(".no_equipment")
    elsif link.save
      redirect_to back_to_part, notice: t(".success", name: equipment.display_name)
    else
      redirect_to back_to_part, alert: link.errors.full_messages.to_sentence
    end
  end

  def destroy
    link = @part.equipment_parts.includes(:equipment).find(params[:id])
    link.destroy!
    redirect_to back_to_part, notice: t(".success", name: link.equipment.display_name), status: :see_other
  end

  private
    def set_part
      @part = Current.user.parts.find(params[:part_id])
    end

    def back_to_part
      part_path(@part, anchor: "equipment")
    end

    # The equipment of the boat a part belongs to, or of all boats for the common stock.
    def equipment_scope
      boats = @part.boat_id ? Current.user.boats.where(id: @part.boat_id) : Current.user.boats
      Equipment.where(boat: boats)
    end
end
