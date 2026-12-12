class BoatsController < ApplicationController
  include AttachmentParams

  before_action :set_boat, only: %i[ show edit update destroy ]

  def show
    @schedule = MaintenanceTask::Schedule.new(@boat.maintenance_tasks, today: Current.user.today)
  end

  def new
    @boat = Current.user.boats.new(kind: :sailboat)
  end

  def create
    @boat = Current.user.boats.new(boat_params)

    if @boat.save
      redirect_to @boat, notice: t(".success", name: @boat.name)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @boat.update(boat_params)
      redirect_to @boat, notice: t(".success")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @boat.destroy!
    redirect_to root_path, notice: t(".success", name: @boat.name), status: :see_other
  end

  private
    def set_boat
      @boat = Current.user.boats.find(params[:id])
    end

    def boat_params
      attributes = params.expect(boat: [ :kind, :name, :builder, :model_label, :year, :length_m, :registration, :home_port,
        :wintering_on, :recommissioning_on, :photo, :remove_photo ])
      keep_attachments(@boat, attributes, one: :photo)
    end
end
