# The spare parts kept for an equipment: a fuel filter for the engine, an
# impeller for its raw water pump, pawls for a winch. A part can fit several
# equipment, and an equipment needs several parts.
class CreateEquipmentParts < ActiveRecord::Migration[8.1]
  def change
    create_table :equipment_parts do |t|
      t.references :equipment, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :part, null: false, foreign_key: { on_delete: :cascade }

      t.timestamps
    end

    add_index :equipment_parts, %i[ equipment_id part_id ], unique: true
  end
end
