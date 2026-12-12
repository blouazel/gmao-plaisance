class HomeController < ApplicationController
  def show
    @boats = Current.user.boats.includes(equipment: :hour_meter_readings)
  end
end
