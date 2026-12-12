# Withdraws a reported fault that turned out not to need a repair. A preventive
# task cannot be cancelled: deactivate its plan instead.
class Boats::MaintenanceTasks::CancellationsController < ApplicationController
  include BoatScoped

  def create
    task = @boat.maintenance_tasks.corrective.open.find(params[:maintenance_task_id])
    task.cancelled!
    redirect_to boat_maintenance_tasks_path(@boat), notice: t(".success", title: task.title), status: :see_other
  end
end
