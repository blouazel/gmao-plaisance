# Loads @equipment from params[:equipment_id], within @boat (see BoatScoped).
module EquipmentScoped
  extend ActiveSupport::Concern

  included do
    before_action :set_equipment
  end

  private
    def set_equipment
      @equipment = @boat.equipment.find(params[:equipment_id])
    end
end
