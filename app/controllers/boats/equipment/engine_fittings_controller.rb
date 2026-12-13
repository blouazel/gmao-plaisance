# Links an engine already on board (created from a boat template, or by hand)
# to an engine of the catalog, and copies its manufacturer plans.
class Boats::Equipment::EngineFittingsController < ApplicationController
  include BoatScoped
  include EquipmentScoped

  def create
    fitting = Equipment::EngineFitting.new(@equipment, engine_model_id: params.dig(:engine_fitting, :engine_model_id))

    if fitting.engine_model.nil?
      redirect_to boat_equipment_path(@boat, @equipment), alert: t(".no_engine_model")
    elsif fitting.save
      redirect_to boat_equipment_path(@boat, @equipment),
        notice: t(".success", name: fitting.engine_model.name, count: @equipment.maintenance_plans.count)
    else
      redirect_to boat_equipment_path(@boat, @equipment), alert: @equipment.errors.full_messages.to_sentence
    end
  end
end
