# Requires a signed-in user on Active Storage's own controllers (see
# config/initializers/active_storage.rb). They do not have the application's
# route helpers, hence main_app.
module ActiveStorageAuthentication
  extend ActiveSupport::Concern
  include Authentication

  private
    def request_authentication
      redirect_to main_app.new_session_path
    end
end
