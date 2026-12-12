# The schedule of a boat ("échéancier") and the page of a task.
class Boats::MaintenanceTasksController < ApplicationController
  include BoatScoped

  def index
    @category = params[:category].presence_in(Equipment.categories.keys)
    tasks = @boat.maintenance_tasks
    tasks = tasks.joins(:equipment).where(equipment: { category: @category }) if @category
    @schedule = MaintenanceTask::Schedule.new(tasks, today: Current.user.today)
  end

  def show
    @task = @boat.maintenance_tasks.includes(:equipment, maintenance_plan: :plan_parts).find(params[:id])
  end
end
