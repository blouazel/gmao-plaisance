class Boats::MaintenancePlansController < ApplicationController
  include BoatScoped
  include EquipmentScoped

  before_action :set_plan, only: %i[ show edit update destroy ]

  def show
    @plan_part = @plan.plan_parts.new
  end

  def new
    @plan = @equipment.maintenance_plans.new
  end

  def create
    @plan = @equipment.maintenance_plans.new(plan_params)

    if @plan.save
      redirect_to boat_equipment_maintenance_plan_path(@boat, @equipment, @plan), notice: t(".success", title: @plan.title)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @plan.update(plan_params)
      redirect_to boat_equipment_maintenance_plan_path(@boat, @equipment, @plan), notice: t(".success")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @plan.destroy!
    redirect_to boat_equipment_path(@boat, @equipment), notice: t(".success", title: @plan.title), status: :see_other
  end

  private
    def set_plan
      @plan = @equipment.maintenance_plans.find(params[:id])
    end

    def plan_params
      permitted = [ :title, :instructions, :interval_months, :interval_count, :interval_unit, :interval_hours, :season ]
      permitted += [ :last_done_on, :last_done_hours ] if action_name == "create"
      permitted << :active if action_name == "update"
      params.expect(maintenance_plan: permitted)
    end
end
