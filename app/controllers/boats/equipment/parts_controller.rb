# Spare parts kept for an equipment, chosen in the stock or named to be
# added to it. Detaching a part leaves it in the stock.
class Boats::Equipment::PartsController < ApplicationController
  include BoatScoped
  include EquipmentScoped

  def create
    link = @equipment.equipment_parts.new(equipment_part_params)

    if link.save
      redirect_to equipment_path, notice: t(".success", name: link.name)
    else
      redirect_to equipment_path, alert: link.errors.full_messages.to_sentence
    end
  end

  def destroy
    link = @equipment.equipment_parts.includes(:part).find(params[:id])
    link.destroy!
    redirect_to equipment_path, notice: t(".success", name: link.name), status: :see_other
  end

  private
    def equipment_path
      boat_equipment_path(@boat, @equipment, anchor: "spare-parts")
    end

    # part_id is checked against the parts usable on the boat: another one is a 404.
    def equipment_part_params
      attributes = params.expect(equipment_part: [ :part_id, :new_part_name, :new_part_unit ])
      attributes[:part_id] = Current.user.parts.usable_on(@boat).find(attributes[:part_id]).id if attributes[:part_id].present?
      attributes
    end
end
