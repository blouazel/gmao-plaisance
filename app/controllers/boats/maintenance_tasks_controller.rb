# The schedule of a boat ("échéancier"), the page of a task, and the faults
# the owner reports (corrective tasks), which stay open until repaired.
class Boats::MaintenanceTasksController < ApplicationController
  include BoatScoped
  include AttachmentParams

  before_action :set_fault, only: %i[ edit update ]

  def index
    @category = params[:category].presence_in(Equipment.categories.keys)
    tasks = @boat.maintenance_tasks
    tasks = tasks.joins(:equipment).where(equipment: { category: @category }) if @category
    @schedule = MaintenanceTask::Schedule.new(tasks, today: Current.user.today)
  end

  def show
    @task = @boat.maintenance_tasks.includes(:equipment, :intervention, maintenance_plan: { plan_parts: :part }).find(params[:id])
  end

  def new
    @task = @boat.maintenance_tasks.corrective.new(equipment: @boat.equipment.find_by(id: params[:equipment_id]))
  end

  def create
    @task = @boat.maintenance_tasks.corrective.new(fault_params)

    if @task.save
      redirect_to boat_maintenance_task_path(@boat, @task), notice: t(".success", title: @task.title)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @task.update(fault_params)
      redirect_to boat_maintenance_task_path(@boat, @task), notice: t(".success")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def set_fault
      @task = @boat.maintenance_tasks.corrective.open.find(params[:id])
    end

    # equipment_id is checked against this boat's equipment: an id from another boat is a 404.
    def fault_params
      attributes = params.expect(maintenance_task: [ :equipment_id, :title, :description, :priority, :due_on, :photo, :remove_photo ])
      attributes[:equipment_id] = @boat.equipment.find(attributes[:equipment_id]).id if attributes[:equipment_id].present?
      keep_attachments(@task, attributes, one: :photo)
    end
end
