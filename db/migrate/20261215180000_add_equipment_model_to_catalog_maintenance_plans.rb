# A catalog plan belongs to a product (manufacturer plan) or to an item of a
# boat template (the life raft's service every three years), never both.
class AddEquipmentModelToCatalogMaintenancePlans < ActiveRecord::Migration[8.1]
  def up
    change_column_null :catalog_maintenance_plans, :product_id, true
    add_reference :catalog_maintenance_plans, :equipment_model, index: false,
      foreign_key: { to_table: :catalog_equipment_models, on_delete: :cascade }
    add_index :catalog_maintenance_plans, [ :equipment_model_id, :key ], unique: true
    add_check_constraint :catalog_maintenance_plans, "num_nonnulls(product_id, equipment_model_id) = 1",
      name: "catalog_maintenance_plans_one_owner"
  end

  # Template plans have nowhere to go back to: they are removed, their copies
  # lose their catalog link (on delete set null).
  def down
    execute "DELETE FROM catalog_maintenance_plans WHERE product_id IS NULL"
    remove_check_constraint :catalog_maintenance_plans, name: "catalog_maintenance_plans_one_owner"
    remove_reference :catalog_maintenance_plans, :equipment_model, index: false,
      foreign_key: { to_table: :catalog_equipment_models, on_delete: :cascade }
    change_column_null :catalog_maintenance_plans, :product_id, false
  end
end
