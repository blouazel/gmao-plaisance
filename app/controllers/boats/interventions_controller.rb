# The maintenance log of a boat ("journal"): every intervention, by year, with
# the labor cost of each year. An intervention closes a task (it then goes
# through MaintenanceTask::Completion) or is entered freely.
class Boats::InterventionsController < ApplicationController
  include BoatScoped
  include AttachmentParams

  before_action :set_intervention, only: %i[ show edit update destroy ]

  def index
    @equipment = @boat.equipment.find(params[:equipment_id]) if params[:equipment_id].present?
    interventions = @boat.interventions.includes(:equipment)
    interventions = interventions.where(equipment_id: @equipment.subtree_ids) if @equipment
    @interventions = interventions.to_a
  end

  def show
  end

  def new
    task = @boat.maintenance_tasks.open.find(params[:maintenance_task_id]) if params[:maintenance_task_id].present?
    equipment = task&.equipment || @boat.equipment.find_by(id: params[:equipment_id])
    @intervention = @boat.interventions.new(maintenance_task: task, equipment: equipment, title: task&.title,
      performed_on: Current.user.today)
    @intervention.hours = equipment.current_hours if equipment&.tracks_hours?
  end

  def create
    if (task = task_from_params)
      completion = MaintenanceTask::Completion.new(task, intervention_params)
      @intervention = completion.intervention
      saved = completion.call
    else
      @intervention = @boat.interventions.new(intervention_params)
      saved = @intervention.save
    end

    if saved
      redirect_to boat_intervention_path(@boat, @intervention), notice: created_notice(completion)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @intervention.update(update_params)
      redirect_to boat_intervention_path(@boat, @intervention), notice: updated_notice
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # Only a free intervention: one that closed a task stays with it in the log.
  def destroy
    return head :unprocessable_entity if @intervention.tied_to_equipment?

    @intervention.destroy!
    redirect_to boat_interventions_path(@boat), notice: t(".success", title: @intervention.title), status: :see_other
  end

  private
    def set_intervention
      @intervention = @boat.interventions.find(params[:id])
    end

    def task_from_params
      id = params.dig(:intervention, :maintenance_task_id)
      @boat.maintenance_tasks.find(id) if id.present?
    end

    # The price of an equipment comes with a replacement (see Boats::Equipment::ReplacementsController).
    def intervention_params
      keep_attachments(Intervention.new, permitted_params.except(:equipment_price), many: %i[ photos invoices ])
    end

    # The equipment of an intervention that closed a task is the task's; a replacement stays on its equipment.
    def update_params
      attributes = permitted_params
      attributes.delete(:equipment_id) if @intervention.tied_to_equipment?
      attributes.delete(:equipment_price) unless @intervention.replacement?
      keep_attachments(@intervention, attributes, many: %i[ photos invoices ])
    end

    # equipment_id is checked against this boat's equipment: an id from another boat is a 404.
    def permitted_params
      attributes = params.expect(intervention: [ :equipment_id, :title, :performed_on, :hours, :performed_by, :provider_name,
        :labor_cost, :equipment_price, :notes, photos: [], invoices: [], stock_movements_attributes: [ [ :id, :part_id, :used_quantity ] ] ])
      attributes[:equipment_id] = @boat.equipment.find(attributes[:equipment_id]).id if attributes[:equipment_id].present?
      attributes
    end

    def updated_notice
      return t(".success") unless (next_task = @intervention.rescheduled_task)

      t(".success_rescheduled", due: helpers.task_due(next_task))
    end

    def created_notice(completion)
      return t(".success", title: @intervention.title) unless completion
      return t(".success_closed", title: @intervention.title) unless (next_task = completion.next_task)

      t(".success_with_next", title: @intervention.title, due: helpers.task_due(next_task))
    end
end
