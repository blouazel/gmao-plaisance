class CreateCatalogEngineModels < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_engine_models do |t|
      t.string :slug, null: false, index: { unique: true }
      t.string :brand, null: false
      t.string :model_ref, null: false
      t.integer :propulsion, null: false
      t.integer :power_hp
      t.decimal :oil_capacity_liters, precision: 10, scale: 2
      t.string :source, null: false
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_check_constraint :catalog_engine_models, "propulsion IN (0, 1)", name: "catalog_engine_models_propulsion_known"
    add_check_constraint :catalog_engine_models, "power_hp > 0", name: "catalog_engine_models_power_positive"
    add_check_constraint :catalog_engine_models, "oil_capacity_liters > 0", name: "catalog_engine_models_oil_capacity_positive"

    create_table :catalog_maintenance_plans do |t|
      t.references :engine_model, null: false, foreign_key: { to_table: :catalog_engine_models, on_delete: :cascade }
      t.string :key, null: false
      t.string :title, null: false
      t.text :instructions
      t.integer :interval_months
      t.integer :interval_hours
      t.integer :season
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :catalog_maintenance_plans, [ :engine_model_id, :key ], unique: true
    add_check_constraint :catalog_maintenance_plans, "interval_months > 0", name: "catalog_maintenance_plans_interval_months_positive"
    add_check_constraint :catalog_maintenance_plans, "interval_hours > 0", name: "catalog_maintenance_plans_interval_hours_positive"
    add_check_constraint :catalog_maintenance_plans, "season IN (0, 1)", name: "catalog_maintenance_plans_season_known"
    add_check_constraint :catalog_maintenance_plans,
      "(season IS NULL AND (interval_months IS NOT NULL OR interval_hours IS NOT NULL)) OR " \
      "(season IS NOT NULL AND interval_months IS NULL AND interval_hours IS NULL)",
      name: "catalog_maintenance_plans_one_trigger"

    create_table :catalog_plan_parts do |t|
      t.references :maintenance_plan, null: false, foreign_key: { to_table: :catalog_maintenance_plans, on_delete: :cascade }
      t.string :name, null: false
      t.string :reference
      t.integer :unit, null: false, default: 0
      t.decimal :quantity, precision: 10, scale: 2, null: false
      t.timestamps
    end
    add_index :catalog_plan_parts, [ :maintenance_plan_id, :name ], unique: true
    add_check_constraint :catalog_plan_parts, "unit IN (0, 1)", name: "catalog_plan_parts_unit_known"
    add_check_constraint :catalog_plan_parts, "quantity > 0", name: "catalog_plan_parts_quantity_positive"

    add_reference :equipment, :catalog_engine_model, foreign_key: { on_delete: :nullify }
    add_reference :maintenance_plans, :catalog_maintenance_plan, foreign_key: { on_delete: :nullify }
    add_reference :plan_parts, :catalog_plan_part, foreign_key: { on_delete: :nullify }
  end
end
