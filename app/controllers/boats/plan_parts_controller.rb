class Boats::PlanPartsController < ApplicationController
  include BoatScoped
  include EquipmentScoped

  before_action :set_plan

  def create
    @plan_part = @plan.plan_parts.new(plan_part_params)

    if @plan_part.save
      redirect_to plan_path, notice: t(".success", name: @plan_part.name)
    else
      render "boats/maintenance_plans/show", status: :unprocessable_entity
    end
  end

  def destroy
    part = @plan.plan_parts.find(params[:id])
    part.destroy!
    redirect_to plan_path, notice: t(".success", name: part.name), status: :see_other
  end

  private
    def set_plan
      @plan = @equipment.maintenance_plans.find(params[:maintenance_plan_id])
    end

    def plan_path
      boat_equipment_maintenance_plan_path(@boat, @equipment, @plan, anchor: "parts")
    end

    def plan_part_params
      params.expect(plan_part: [ :name, :quantity, :unit ])
    end
end
