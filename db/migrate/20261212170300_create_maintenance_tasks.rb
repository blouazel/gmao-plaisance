class CreateMaintenanceTasks < ActiveRecord::Migration[8.1]
  def change
    create_table :maintenance_tasks do |t|
      t.references :boat, null: false, foreign_key: true, index: false
      t.bigint :equipment_id, null: false
      t.bigint :maintenance_plan_id
      t.integer :kind, null: false, default: 0
      t.string :title, null: false
      t.date :baseline_on
      t.integer :baseline_hours
      t.date :due_on
      t.integer :due_hours
      t.integer :state, null: false, default: 0

      t.timestamps
    end

    add_index :maintenance_tasks, [ :boat_id, :state ]
    add_index :maintenance_tasks, :equipment_id
    # An active plan has exactly one open task.
    add_index :maintenance_tasks, :maintenance_plan_id, unique: true, where: "state = 0",
      name: "index_maintenance_tasks_one_open_per_plan"
    add_index :maintenance_tasks, :maintenance_plan_id

    add_foreign_key :maintenance_tasks, :equipment, column: [ :boat_id, :equipment_id ], primary_key: [ :boat_id, :id ],
      name: "fk_maintenance_tasks_equipment_same_boat", on_delete: :cascade
    add_foreign_key :maintenance_tasks, :maintenance_plans, column: [ :equipment_id, :maintenance_plan_id ],
      primary_key: [ :equipment_id, :id ], name: "fk_maintenance_tasks_plan_same_equipment", on_delete: :cascade

    add_check_constraint :maintenance_tasks, "kind IN (0, 1)", name: "maintenance_tasks_kind_known"
    add_check_constraint :maintenance_tasks, "state IN (0, 1, 2)", name: "maintenance_tasks_state_known"
    add_check_constraint :maintenance_tasks, "(kind = 0) = (maintenance_plan_id IS NOT NULL)",
      name: "maintenance_tasks_preventive_has_plan"
    add_check_constraint :maintenance_tasks, "due_hours >= 0 AND baseline_hours >= 0",
      name: "maintenance_tasks_hours_positive"
  end
end
