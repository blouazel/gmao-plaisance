class ApplicationController < ActionController::Base
  include Authentication
  allow_browser versions: :modern

  stale_when_importmap_changes

  around_action :use_user_time_zone

  private
    def use_user_time_zone(&)
      Time.use_zone(Current.user&.time_zone || Time.zone, &)
    end
end
