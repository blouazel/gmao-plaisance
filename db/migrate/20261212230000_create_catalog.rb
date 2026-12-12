class CreateCatalog < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_boat_models do |t|
      t.string :slug, null: false, index: { unique: true }
      t.string :name, null: false
      t.integer :kind, null: false
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_check_constraint :catalog_boat_models, "kind IN (0, 1)", name: "catalog_boat_models_kind_known"

    create_table :catalog_equipment_models do |t|
      t.references :boat_model, null: false, foreign_key: { to_table: :catalog_boat_models, on_delete: :cascade }
      t.references :parent, foreign_key: { to_table: :catalog_equipment_models, on_delete: :cascade }
      t.string :key, null: false
      t.string :name, null: false
      t.integer :category
      t.boolean :tracks_hours, null: false, default: false
      t.boolean :per_engine, null: false, default: false
      t.boolean :preselected, null: false, default: true
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :catalog_equipment_models, [ :boat_model_id, :key ], unique: true
    add_check_constraint :catalog_equipment_models, "category BETWEEN 0 AND 12", name: "catalog_equipment_models_category_known"

    add_reference :boats, :catalog_boat_model, foreign_key: { on_delete: :nullify }
    add_reference :equipment, :catalog_equipment_model, foreign_key: { on_delete: :nullify }
  end
end
