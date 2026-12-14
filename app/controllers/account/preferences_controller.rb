# Theme and time zone of the account. The theme button of the header saves
# its choice here too, in the background (JSON).
class Account::PreferencesController < ApplicationController
  def update
    @user = Current.user

    respond_to do |format|
      if @user.update(preferences_params)
        format.html { redirect_to account_path, notice: t(".success"), status: :see_other }
        format.json { head :no_content }
      else
        format.html { render "accounts/show", status: :unprocessable_entity }
        format.json { head :unprocessable_entity }
      end
    end
  end

  private
    def preferences_params
      params.expect(user: %i[ theme time_zone ])
    end
end
