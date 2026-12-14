# The account's email reminder settings: on or off, delays in days, hours
# threshold, weekly digest, and which boats get reminders.
class ReminderSettingsController < ApplicationController
  REMINDER_SLOTS = 3

  before_action :set_user

  def edit
  end

  def update
    saved = User.transaction do
      @user.update(settings_params) && update_boats
    end

    if saved
      redirect_to edit_reminder_settings_path, notice: t(".success")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def set_user
      @user = Current.user
      @boats = @user.boats.to_a
    end

    def settings_params
      params.expect(user: [ :reminders_enabled, :hours_threshold_pct, :weekly_digest, reminder_days: [] ])
    end

    # Boats are switched through Current.user.boats only: other ids are ignored.
    def update_boats
      enabled = Array(params.dig(:user, :boat_ids)).compact_blank.map(&:to_s)
      @boats.each { |boat| boat.update!(reminders_enabled: enabled.include?(boat.id.to_s)) }
    end
end
