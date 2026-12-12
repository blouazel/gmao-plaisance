class CreateBoats < ActiveRecord::Migration[8.1]
  def change
    create_table :boats do |t|
      t.references :user, null: false, foreign_key: true
      t.integer :kind, null: false
      t.string :name, null: false
      t.string :builder
      t.string :model_label
      t.integer :year
      t.decimal :length_m, precision: 5, scale: 2
      t.string :registration
      t.string :home_port
      t.boolean :reminders_enabled, null: false, default: true

      t.timestamps
    end

    add_check_constraint :boats, "kind IN (0, 1)", name: "boats_kind_known"
    add_check_constraint :boats, "length_m > 0", name: "boats_length_m_positive"
    add_check_constraint :boats, "year BETWEEN 1850 AND 2200", name: "boats_year_range"
  end
end
