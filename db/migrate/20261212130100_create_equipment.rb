class CreateEquipment < ActiveRecord::Migration[8.1]
  def change
    create_table :equipment do |t|
      t.references :boat, null: false, foreign_key: true, index: false
      t.bigint :parent_id
      t.string :name, null: false
      t.string :brand
      t.string :model_ref
      t.string :serial_number
      t.date :installed_on
      t.date :warranty_until
      t.boolean :tracks_hours, null: false, default: false
      t.integer :side
      t.integer :position, null: false, default: 0

      t.timestamps
    end

    # (boat_id, id) is unique so that a child can reference its parent *within the same boat*.
    add_index :equipment, [ :boat_id, :id ], unique: true
    add_index :equipment, [ :boat_id, :parent_id, :position ]
    add_foreign_key :equipment, :equipment, column: [ :boat_id, :parent_id ], primary_key: [ :boat_id, :id ],
      name: "fk_equipment_parent_same_boat"

    add_check_constraint :equipment, "side IN (0, 1, 2)", name: "equipment_side_known"
    add_check_constraint :equipment, "parent_id <> id", name: "equipment_not_own_parent"
  end
end
