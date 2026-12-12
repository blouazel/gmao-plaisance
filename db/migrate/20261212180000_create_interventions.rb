# The maintenance log: what was done, when, at how many hours, by whom and for
# how much. An intervention closes at most one task; a free one closes none.
class CreateInterventions < ActiveRecord::Migration[8.1]
  def change
    create_table :interventions do |t|
      t.references :boat, null: false, foreign_key: true, index: false
      t.bigint :equipment_id, null: false
      t.references :maintenance_task, foreign_key: { on_delete: :nullify }, index: { unique: true }
      t.string :title, null: false
      t.date :performed_on, null: false
      t.integer :hours
      t.integer :performed_by, null: false, default: 0
      t.string :provider_name
      t.integer :labor_cost_cents
      t.text :notes

      t.timestamps
    end

    add_index :interventions, [ :boat_id, :performed_on ]
    add_index :interventions, [ :equipment_id, :performed_on ]

    add_foreign_key :interventions, :equipment, column: [ :boat_id, :equipment_id ], primary_key: [ :boat_id, :id ],
      name: "fk_interventions_equipment_same_boat", on_delete: :cascade

    add_check_constraint :interventions, "performed_by IN (0, 1)", name: "interventions_performed_by_known"
    add_check_constraint :interventions, "hours >= 0", name: "interventions_hours_positive"
    add_check_constraint :interventions, "labor_cost_cents >= 0", name: "interventions_labor_cost_positive"
  end
end
