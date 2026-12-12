class CreateMaintenancePlans < ActiveRecord::Migration[8.1]
  def change
    create_table :maintenance_plans do |t|
      t.references :equipment, null: false, foreign_key: true, index: false
      t.string :title, null: false
      t.text :instructions
      t.integer :interval_months
      t.integer :interval_hours
      t.integer :season
      t.boolean :active, null: false, default: true

      t.timestamps
    end

    # (equipment_id, id) is unique so that a task can reference its plan *on the same equipment*.
    add_index :maintenance_plans, [ :equipment_id, :id ], unique: true

    add_check_constraint :maintenance_plans, "interval_months > 0", name: "maintenance_plans_interval_months_positive"
    add_check_constraint :maintenance_plans, "interval_hours > 0", name: "maintenance_plans_interval_hours_positive"
    add_check_constraint :maintenance_plans, "season IN (0, 1)", name: "maintenance_plans_season_known"
    add_check_constraint :maintenance_plans,
      "(season IS NULL AND (interval_months IS NOT NULL OR interval_hours IS NOT NULL)) " \
      "OR (season IS NOT NULL AND interval_months IS NULL AND interval_hours IS NULL)",
      name: "maintenance_plans_one_trigger"
  end
end
