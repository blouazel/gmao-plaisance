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
    part = @plan.plan_parts.includes(:part).find(params[:id])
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
      attributes = params.expect(plan_part: [ :part_id, :new_part_name, :new_part_unit, :quantity ])
      attributes[:part_id] = Current.user.parts.usable_on(@boat).find(attributes[:part_id]).id if attributes[:part_id].present?
      attributes
    end
end
