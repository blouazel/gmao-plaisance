# "+ Intervention" from the dashboard: goes straight to the form of the only
# boat, or asks which boat first.
class InterventionsController < ApplicationController
  def new
    @boats = Current.user.boats
    return redirect_to new_boat_path if @boats.empty?

    redirect_to new_boat_intervention_path(@boats.first) if @boats.one?
  end
end
