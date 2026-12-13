# The catalog of engines becomes a catalog of products: engines and propellers.
class OpenTheCatalogToPropellers < ActiveRecord::Migration[8.1]
  def change
    rename_table :catalog_engine_models, :catalog_products
    add_column :catalog_products, :kind, :integer, null: false, default: 0
    change_column_null :catalog_products, :propulsion, true
    add_check_constraint :catalog_products, "kind IN (0, 1)", name: "catalog_products_kind_known"
    add_check_constraint :catalog_products, "kind <> 0 OR propulsion IS NOT NULL", name: "catalog_products_engine_propulsion"

    rename_column :catalog_maintenance_plans, :engine_model_id, :product_id
    rename_column :equipment, :catalog_engine_model_id, :catalog_product_id
  end
end
