# Sends the optional weekly digest (see User::WeeklyDigest). Runs every hour
# (config/recurring.yml); each account gets it on Monday from 7 am, its time.
class WeeklyDigestJob < ApplicationJob
  queue_as :default

  def perform(now: Time.current)
    User.where(weekly_digest: true).find_each do |user|
      User::WeeklyDigest.new(user).deliver(now)
    rescue StandardError => error
      Rails.error.report(error, context: { user_id: user.id })
    end
  end
end
