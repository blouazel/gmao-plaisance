# Dashboard: what is overdue, what is coming, where the engine hours stand.
class HomeController < ApplicationController
  UPCOMING_PREVIEW = 5
  SHOPPING_PREVIEW = 3

  def show
    @boats = Current.user.boats.includes(equipment: [ :hour_meter_readings, :maintenance_tasks ])
    @boat = @boats.find { |boat| boat.id.to_s == params[:boat_id] }
    @category = params[:category].presence_in(Equipment.categories.keys)
    @schedule = MaintenanceTask::Schedule.new(filtered_tasks, today: Current.user.today)
    @all_upcoming = params[:upcoming] == "all"
    @shopping_list = Part::ShoppingList.new(Current.user, boat: @boat)
  end

  private
    def filtered_tasks
      tasks = @boat ? @boat.maintenance_tasks : Current.user.maintenance_tasks
      tasks = tasks.joins(:equipment).where(equipment: { category: @category }) if @category
      tasks
    end

    helper_method def filters
      { boat_id: @boat&.id, category: @category }.compact
    end
end
