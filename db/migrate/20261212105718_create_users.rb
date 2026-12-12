class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :email_address, null: false
      t.string :password_digest, null: false
      t.string :time_zone, null: false, default: "Europe/Paris"
      t.integer :reminder_days, array: true, null: false, default: [ 30, 7 ]
      t.integer :hours_threshold_pct, null: false, default: 10

      t.timestamps
    end
    add_index :users, :email_address, unique: true
    add_check_constraint :users, "hours_threshold_pct BETWEEN 1 AND 100", name: "users_hours_threshold_pct_range"
  end
end
