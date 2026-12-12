# Parts expected by a plan. Stock arrives at step 4: a part_id will then link
# each line to a Part of the owner's stock.
class CreatePlanParts < ActiveRecord::Migration[8.1]
  def change
    create_table :plan_parts do |t|
      t.references :maintenance_plan, null: false, foreign_key: true
      t.string :name, null: false
      t.decimal :quantity, precision: 10, scale: 2, null: false
      t.integer :unit, null: false, default: 0

      t.timestamps
    end

    add_check_constraint :plan_parts, "quantity > 0", name: "plan_parts_quantity_positive"
    add_check_constraint :plan_parts, "unit IN (0, 1)", name: "plan_parts_unit_known"
  end
end
