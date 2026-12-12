class Boats::HourMeterReadingsController < ApplicationController
  include BoatScoped

  before_action :set_equipment

  def new
    @reading = @equipment.hour_meter_readings.new(read_on: Current.user.today)
  end

  def create
    @reading = @equipment.hour_meter_readings.new(reading_params)

    if @reading.save_in_sequence
      redirect_to @boat, notice: t(".success", equipment: @equipment.display_name,
        hours: HourMeterReading.format_hours(@reading.hours))
    else
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    @equipment.hour_meter_readings.find(params[:id]).destroy!
    redirect_to boat_equipment_path(@boat, @equipment), notice: t(".success"), status: :see_other
  end

  private
    def set_equipment
      @equipment = @boat.equipment.find(params[:equipment_id])
    end

    def reading_params
      params.expect(hour_meter_reading: [ :read_on, :hours ])
    end
end
