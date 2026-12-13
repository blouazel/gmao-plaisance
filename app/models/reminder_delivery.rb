# One email reminder sent for a task. The unique index on (task, kind,
# days_before) makes the daily scan replayable: a reminder already recorded is
# never sent again (see ReminderDelivery::Scan).
#
# - days_before: the due date is within one of the account's reminder delays
#   (J-30, J-7 by default), recorded with that delay;
# - hours:       the hours left are within the account's threshold
#   (10 % of the interval by default);
# - overdue:     the task has just become overdue.
class ReminderDelivery < ApplicationRecord
  belongs_to :maintenance_task

  enum :kind, { days_before: 0, hours: 1, overdue: 2 }, validate: true

  validates :days_before, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :days_before, comparison: { greater_than: 0 }, if: :days_before?
  validates :days_before, comparison: { equal_to: 0 }, unless: :days_before?
end
