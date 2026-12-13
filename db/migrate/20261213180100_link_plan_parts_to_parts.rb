# A plan's parts now come from the stock: each named part of a plan becomes a
# part of its owner's common stock (one per name), and the plan points at it.
# The same part listed twice in a plan is merged, quantities added up.
class LinkPlanPartsToParts < ActiveRecord::Migration[8.1]
  def up
    add_reference :plan_parts, :part, foreign_key: true, index: false

    execute <<~SQL
      INSERT INTO parts (user_id, name, unit, quantity_on_hand, created_at, updated_at)
      SELECT DISTINCT ON (boats.user_id, lower(plan_parts.name)) boats.user_id, plan_parts.name, plan_parts.unit, 0, now(), now()
      FROM plan_parts
      JOIN maintenance_plans ON maintenance_plans.id = plan_parts.maintenance_plan_id
      JOIN equipment ON equipment.id = maintenance_plans.equipment_id
      JOIN boats ON boats.id = equipment.boat_id
      ORDER BY boats.user_id, lower(plan_parts.name), plan_parts.id
    SQL

    execute <<~SQL
      UPDATE plan_parts SET part_id = parts.id
      FROM maintenance_plans, equipment, boats, parts
      WHERE maintenance_plans.id = plan_parts.maintenance_plan_id
        AND equipment.id = maintenance_plans.equipment_id
        AND boats.id = equipment.boat_id
        AND parts.user_id = boats.user_id AND parts.boat_id IS NULL
        AND lower(parts.name) = lower(plan_parts.name)
    SQL

    execute <<~SQL
      UPDATE plan_parts SET quantity = merged.total
      FROM (SELECT min(id) AS id, sum(quantity) AS total FROM plan_parts
            GROUP BY maintenance_plan_id, part_id HAVING count(*) > 1) AS merged
      WHERE plan_parts.id = merged.id
    SQL

    execute <<~SQL
      DELETE FROM plan_parts USING plan_parts AS kept
      WHERE plan_parts.maintenance_plan_id = kept.maintenance_plan_id
        AND plan_parts.part_id = kept.part_id AND plan_parts.id > kept.id
    SQL

    change_column_null :plan_parts, :part_id, false
    add_index :plan_parts, [ :maintenance_plan_id, :part_id ], unique: true
    remove_index :plan_parts, :maintenance_plan_id
    remove_check_constraint :plan_parts, name: "plan_parts_unit_known"
    remove_column :plan_parts, :name
    remove_column :plan_parts, :unit
  end

  def down
    add_column :plan_parts, :name, :string
    add_column :plan_parts, :unit, :integer, null: false, default: 0

    execute <<~SQL
      UPDATE plan_parts SET name = parts.name, unit = parts.unit
      FROM parts WHERE parts.id = plan_parts.part_id
    SQL

    change_column_null :plan_parts, :name, false
    add_check_constraint :plan_parts, "unit IN (0, 1)", name: "plan_parts_unit_known"
    add_index :plan_parts, :maintenance_plan_id
    remove_index :plan_parts, [ :maintenance_plan_id, :part_id ]
    remove_reference :plan_parts, :part, foreign_key: true, index: false
  end
end
