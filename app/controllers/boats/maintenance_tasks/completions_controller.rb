# Marks a task as done: MaintenanceTask::Completion closes it and opens the next one.
class Boats::MaintenanceTasks::CompletionsController < ApplicationController
  include BoatScoped

  before_action :set_task

  def new
    @completion = MaintenanceTask::Completion.new(@task, performed_on: Current.user.today,
      hours: (@task.equipment.current_hours if @task.equipment.tracks_hours?))
  end

  def create
    @completion = MaintenanceTask::Completion.new(@task, completion_params)

    if @completion.call
      redirect_to boat_maintenance_tasks_path(@boat), notice: notice_for(@completion)
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def set_task
      @task = @boat.maintenance_tasks.open.find(params[:maintenance_task_id])
    end

    def completion_params
      params.expect(completion: [ :performed_on, :hours ])
    end

    def notice_for(completion)
      next_task = completion.next_task or return t(".success", title: @task.title)

      due = [
        (l(next_task.due_on, format: :long) if next_task.due_on),
        (helpers.format_hours(next_task.due_hours) if next_task.due_hours)
      ].compact.join(t(".or"))
      t(".success_with_next", title: @task.title, due: due)
    end
end
