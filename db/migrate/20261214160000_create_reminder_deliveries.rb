# Email reminders (step 5): one row per reminder sent for a task, so that a
# replayed scan never sends the same reminder twice. days_before is 0 for the
# hours and overdue reminders, so that the unique index covers them too.
class CreateReminderDeliveries < ActiveRecord::Migration[8.1]
  def change
    create_table :reminder_deliveries do |t|
      t.references :maintenance_task, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.integer :kind, null: false
      t.integer :days_before, null: false, default: 0
      t.datetime :sent_at, null: false

      t.index %i[maintenance_task_id kind days_before], unique: true, name: "index_reminder_deliveries_idempotence"
      t.check_constraint "kind IN (0, 1, 2)", name: "reminder_deliveries_kind_known"
      t.check_constraint "days_before >= 0", name: "reminder_deliveries_days_before_positive"
    end

    # Global switch for the reminders, next to the per-boat one, and the last
    # weekly digest sent (in the account's time zone), so that it goes once a week.
    add_column :users, :reminders_enabled, :boolean, default: true, null: false
    add_column :users, :weekly_digest_sent_on, :date
  end
end
