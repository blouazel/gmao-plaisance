# The account page: preferences, data export, sign out, and the deletion of
# the account with everything in it, once the password is confirmed.
class AccountsController < ApplicationController
  rate_limit to: 10, within: 3.minutes, only: :destroy,
    with: -> { redirect_to account_path, alert: t(".rate_limited") }

  def show
    @user = Current.user
  end

  def destroy
    @user = Current.user

    if @user.destroy_with_password(params[:password])
      cookies.delete(:session_id)
      redirect_to new_registration_path, notice: t(".success"), status: :see_other
    else
      render :show, status: :unprocessable_entity
    end
  end
end
