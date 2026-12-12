# Loads @boat from params[:boat_id], always through the signed-in user's boats:
# a boat of another account is a 404.
module BoatScoped
  extend ActiveSupport::Concern

  included do
    before_action :set_boat
  end

  private
    def set_boat
      @boat = Current.user.boats.find(params[:boat_id])
    end
end
