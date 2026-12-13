# The spare parts stock of an account: a part is shared by all the boats of
# its owner, or belongs to one boat (a propeller that fits only her).
# quantity_on_hand is a cache of the sum of the part's stock movements, kept
# in the same transaction as each movement.
class CreateParts < ActiveRecord::Migration[8.1]
  def change
    # Lets a part point at a boat of the same account.
    add_index :boats, [ :user_id, :id ], unique: true

    create_table :parts do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.bigint :boat_id
      t.string :name, null: false
      t.string :reference
      t.integer :unit, null: false, default: 0
      t.integer :unit_price_cents
      t.string :location
      t.decimal :quantity_on_hand, precision: 10, scale: 2, null: false, default: 0
      t.decimal :reorder_threshold, precision: 10, scale: 2

      t.timestamps
    end

    add_index :parts, "user_id, COALESCE(boat_id, 0), lower(name)", unique: true, name: "index_parts_unique_name"
    add_index :parts, :boat_id
    add_foreign_key :parts, :boats, column: [ :user_id, :boat_id ], primary_key: [ :user_id, :id ],
      name: "fk_parts_boat_same_user", on_delete: :cascade
    add_check_constraint :parts, "unit IN (0, 1)", name: "parts_unit_known"
    add_check_constraint :parts, "unit_price_cents >= 0", name: "parts_unit_price_positive"
    add_check_constraint :parts, "reorder_threshold >= 0", name: "parts_reorder_threshold_positive"

    create_table :stock_movements do |t|
      t.references :part, null: false, foreign_key: true
      t.references :intervention, foreign_key: { on_delete: :cascade }
      t.integer :kind, null: false
      t.decimal :quantity, precision: 10, scale: 2, null: false
      t.date :occurred_on, null: false

      t.timestamps
    end

    add_index :stock_movements, [ :intervention_id, :part_id ], unique: true, where: "intervention_id IS NOT NULL",
      name: "index_stock_movements_one_per_part_and_intervention"
    add_check_constraint :stock_movements, "kind IN (0, 1, 2)", name: "stock_movements_kind_known"
    add_check_constraint :stock_movements, "quantity <> 0", name: "stock_movements_quantity_not_zero"
    add_check_constraint :stock_movements, "kind <> 0 OR quantity > 0", name: "stock_movements_purchase_adds"
    add_check_constraint :stock_movements, "kind <> 1 OR quantity < 0", name: "stock_movements_consumption_removes"
    add_check_constraint :stock_movements, "(kind = 1) = (intervention_id IS NOT NULL)", name: "stock_movements_consumption_has_intervention"
  end
end
