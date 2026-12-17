# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_17_110000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "boats", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.integer "kind", null: false
    t.string "name", null: false
    t.string "builder"
    t.string "model_label"
    t.integer "year"
    t.decimal "length_m", precision: 5, scale: 2
    t.string "registration"
    t.string "home_port"
    t.boolean "reminders_enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "wintering_on", default: "2000-10-15", null: false
    t.date "recommissioning_on", default: "2000-04-01", null: false
    t.bigint "catalog_boat_model_id"
    t.index ["catalog_boat_model_id"], name: "index_boats_on_catalog_boat_model_id"
    t.index ["user_id", "id"], name: "index_boats_on_user_id_and_id", unique: true
    t.index ["user_id"], name: "index_boats_on_user_id"
    t.check_constraint "kind = ANY (ARRAY[0, 1])", name: "boats_kind_known"
    t.check_constraint "length_m > 0::numeric", name: "boats_length_m_positive"
    t.check_constraint "year >= 1850 AND year <= 2200", name: "boats_year_range"
  end

  create_table "catalog_boat_models", force: :cascade do |t|
    t.string "slug", null: false
    t.string "name", null: false
    t.integer "kind", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_catalog_boat_models_on_slug", unique: true
    t.check_constraint "kind = ANY (ARRAY[0, 1])", name: "catalog_boat_models_kind_known"
  end

  create_table "catalog_equipment_models", force: :cascade do |t|
    t.bigint "boat_model_id", null: false
    t.bigint "parent_id"
    t.string "key", null: false
    t.string "name", null: false
    t.integer "category"
    t.boolean "tracks_hours", default: false, null: false
    t.boolean "per_engine", default: false, null: false
    t.boolean "preselected", default: true, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["boat_model_id", "key"], name: "index_catalog_equipment_models_on_boat_model_id_and_key", unique: true
    t.index ["boat_model_id"], name: "index_catalog_equipment_models_on_boat_model_id"
    t.index ["parent_id"], name: "index_catalog_equipment_models_on_parent_id"
    t.check_constraint "category >= 0 AND category <= 13", name: "catalog_equipment_models_category_known"
  end

  create_table "catalog_maintenance_plans", force: :cascade do |t|
    t.bigint "product_id"
    t.string "key", null: false
    t.string "title", null: false
    t.text "instructions"
    t.integer "interval_months"
    t.integer "interval_hours"
    t.integer "season"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "equipment_model_id"
    t.index ["equipment_model_id", "key"], name: "index_catalog_maintenance_plans_on_equipment_model_id_and_key", unique: true
    t.index ["product_id", "key"], name: "index_catalog_maintenance_plans_on_product_id_and_key", unique: true
    t.index ["product_id"], name: "index_catalog_maintenance_plans_on_product_id"
    t.check_constraint "interval_hours > 0", name: "catalog_maintenance_plans_interval_hours_positive"
    t.check_constraint "interval_months > 0", name: "catalog_maintenance_plans_interval_months_positive"
    t.check_constraint "num_nonnulls(product_id, equipment_model_id) = 1", name: "catalog_maintenance_plans_one_owner"
    t.check_constraint "season = ANY (ARRAY[0, 1])", name: "catalog_maintenance_plans_season_known"
    t.check_constraint "season IS NULL AND (interval_months IS NOT NULL OR interval_hours IS NOT NULL) OR season IS NOT NULL AND interval_months IS NULL AND interval_hours IS NULL", name: "catalog_maintenance_plans_one_trigger"
  end

  create_table "catalog_plan_parts", force: :cascade do |t|
    t.bigint "maintenance_plan_id", null: false
    t.string "name", null: false
    t.string "reference"
    t.integer "unit", default: 0, null: false
    t.decimal "quantity", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["maintenance_plan_id", "name"], name: "index_catalog_plan_parts_on_maintenance_plan_id_and_name", unique: true
    t.index ["maintenance_plan_id"], name: "index_catalog_plan_parts_on_maintenance_plan_id"
    t.check_constraint "quantity > 0::numeric", name: "catalog_plan_parts_quantity_positive"
    t.check_constraint "unit <> 0 OR quantity = trunc(quantity)", name: "catalog_plan_parts_pieces_whole"
    t.check_constraint "unit = ANY (ARRAY[0, 1])", name: "catalog_plan_parts_unit_known"
  end

  create_table "catalog_products", force: :cascade do |t|
    t.string "slug", null: false
    t.string "brand", null: false
    t.string "model_ref", null: false
    t.integer "propulsion"
    t.integer "power_hp"
    t.decimal "oil_capacity_liters", precision: 10, scale: 2
    t.string "source", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "kind", default: 0, null: false
    t.index ["slug"], name: "index_catalog_products_on_slug", unique: true
    t.check_constraint "kind <> 0 OR propulsion IS NOT NULL", name: "catalog_products_engine_propulsion"
    t.check_constraint "kind = ANY (ARRAY[0, 1])", name: "catalog_products_kind_known"
    t.check_constraint "oil_capacity_liters > 0::numeric", name: "catalog_engine_models_oil_capacity_positive"
    t.check_constraint "power_hp > 0", name: "catalog_engine_models_power_positive"
    t.check_constraint "propulsion = ANY (ARRAY[0, 1])", name: "catalog_engine_models_propulsion_known"
  end

  create_table "equipment", force: :cascade do |t|
    t.bigint "boat_id", null: false
    t.bigint "parent_id"
    t.string "name", null: false
    t.string "brand"
    t.string "model_ref"
    t.string "serial_number"
    t.date "installed_on"
    t.date "warranty_until"
    t.boolean "tracks_hours", default: false, null: false
    t.integer "side"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "category"
    t.bigint "catalog_equipment_model_id"
    t.bigint "catalog_product_id"
    t.index ["boat_id", "id"], name: "index_equipment_on_boat_id_and_id", unique: true
    t.index ["boat_id", "parent_id", "position"], name: "index_equipment_on_boat_id_and_parent_id_and_position"
    t.index ["catalog_equipment_model_id"], name: "index_equipment_on_catalog_equipment_model_id"
    t.index ["catalog_product_id"], name: "index_equipment_on_catalog_product_id"
    t.check_constraint "category >= 0 AND category <= 13", name: "equipment_category_known"
    t.check_constraint "parent_id <> id", name: "equipment_not_own_parent"
    t.check_constraint "side = ANY (ARRAY[0, 1, 2])", name: "equipment_side_known"
  end

  create_table "equipment_parts", force: :cascade do |t|
    t.bigint "equipment_id", null: false
    t.bigint "part_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["equipment_id", "part_id"], name: "index_equipment_parts_on_equipment_id_and_part_id", unique: true
    t.index ["part_id"], name: "index_equipment_parts_on_part_id"
  end

  create_table "equipment_replacements", force: :cascade do |t|
    t.bigint "equipment_id", null: false
    t.bigint "intervention_id", null: false
    t.string "previous_brand"
    t.string "previous_model_ref"
    t.string "previous_serial_number"
    t.date "previous_installed_on"
    t.bigint "previous_catalog_product_id"
    t.integer "previous_hours"
    t.string "brand"
    t.string "model_ref"
    t.string "serial_number"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["equipment_id"], name: "index_equipment_replacements_on_equipment_id"
    t.index ["intervention_id"], name: "index_equipment_replacements_on_intervention_id", unique: true
    t.index ["previous_catalog_product_id"], name: "index_equipment_replacements_on_previous_catalog_product_id"
    t.check_constraint "previous_hours >= 0", name: "equipment_replacements_previous_hours_positive"
  end

  create_table "hour_meter_readings", force: :cascade do |t|
    t.bigint "equipment_id", null: false
    t.date "read_on", null: false
    t.integer "hours", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "intervention_id"
    t.bigint "equipment_replacement_id"
    t.index ["equipment_id", "read_on", "hours"], name: "index_hour_meter_readings_chronology"
    t.index ["equipment_replacement_id"], name: "index_hour_meter_readings_on_equipment_replacement_id"
    t.index ["intervention_id"], name: "index_hour_meter_readings_on_intervention_id", unique: true
    t.check_constraint "hours >= 0", name: "hour_meter_readings_hours_positive"
  end

  create_table "interventions", force: :cascade do |t|
    t.bigint "boat_id", null: false
    t.bigint "equipment_id", null: false
    t.bigint "maintenance_task_id"
    t.string "title", null: false
    t.date "performed_on", null: false
    t.integer "hours"
    t.integer "performed_by", default: 0, null: false
    t.string "provider_name"
    t.integer "labor_cost_cents"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "equipment_price_cents"
    t.index ["boat_id", "performed_on"], name: "index_interventions_on_boat_id_and_performed_on"
    t.index ["equipment_id", "performed_on"], name: "index_interventions_on_equipment_id_and_performed_on"
    t.index ["maintenance_task_id"], name: "index_interventions_on_maintenance_task_id", unique: true
    t.check_constraint "equipment_price_cents >= 0", name: "interventions_equipment_price_positive"
    t.check_constraint "hours >= 0", name: "interventions_hours_positive"
    t.check_constraint "labor_cost_cents >= 0", name: "interventions_labor_cost_positive"
    t.check_constraint "performed_by = ANY (ARRAY[0, 1])", name: "interventions_performed_by_known"
  end

  create_table "maintenance_plans", force: :cascade do |t|
    t.bigint "equipment_id", null: false
    t.string "title", null: false
    t.text "instructions"
    t.integer "interval_months"
    t.integer "interval_hours"
    t.integer "season"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "catalog_maintenance_plan_id"
    t.index ["catalog_maintenance_plan_id"], name: "index_maintenance_plans_on_catalog_maintenance_plan_id"
    t.index ["equipment_id", "id"], name: "index_maintenance_plans_on_equipment_id_and_id", unique: true
    t.check_constraint "interval_hours > 0", name: "maintenance_plans_interval_hours_positive"
    t.check_constraint "interval_months > 0", name: "maintenance_plans_interval_months_positive"
    t.check_constraint "season = ANY (ARRAY[0, 1])", name: "maintenance_plans_season_known"
    t.check_constraint "season IS NULL AND (interval_months IS NOT NULL OR interval_hours IS NOT NULL) OR season IS NOT NULL AND interval_months IS NULL AND interval_hours IS NULL", name: "maintenance_plans_one_trigger"
  end

  create_table "maintenance_tasks", force: :cascade do |t|
    t.bigint "boat_id", null: false
    t.bigint "equipment_id", null: false
    t.bigint "maintenance_plan_id"
    t.integer "kind", default: 0, null: false
    t.string "title", null: false
    t.date "baseline_on"
    t.integer "baseline_hours"
    t.date "due_on"
    t.integer "due_hours"
    t.integer "state", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.integer "priority", default: 1, null: false
    t.index ["boat_id", "state"], name: "index_maintenance_tasks_on_boat_id_and_state"
    t.index ["equipment_id"], name: "index_maintenance_tasks_on_equipment_id"
    t.index ["maintenance_plan_id"], name: "index_maintenance_tasks_on_maintenance_plan_id"
    t.index ["maintenance_plan_id"], name: "index_maintenance_tasks_one_open_per_plan", unique: true, where: "(state = 0)"
    t.check_constraint "(kind = 0) = (maintenance_plan_id IS NOT NULL)", name: "maintenance_tasks_preventive_has_plan"
    t.check_constraint "due_hours >= 0 AND baseline_hours >= 0", name: "maintenance_tasks_hours_positive"
    t.check_constraint "kind = ANY (ARRAY[0, 1])", name: "maintenance_tasks_kind_known"
    t.check_constraint "priority = ANY (ARRAY[0, 1, 2])", name: "maintenance_tasks_priority_known"
    t.check_constraint "state = ANY (ARRAY[0, 1, 2])", name: "maintenance_tasks_state_known"
  end

  create_table "parts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "boat_id"
    t.string "name", null: false
    t.string "reference"
    t.integer "unit", default: 0, null: false
    t.integer "unit_price_cents"
    t.string "location"
    t.decimal "quantity_on_hand", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "reorder_threshold", precision: 10, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "supplier_url", limit: 2000
    t.string "manufacturer"
    t.index "user_id, COALESCE(boat_id, (0)::bigint), lower((name)::text)", name: "index_parts_unique_name", unique: true
    t.index ["boat_id"], name: "index_parts_on_boat_id"
    t.check_constraint "reorder_threshold >= 0::numeric", name: "parts_reorder_threshold_positive"
    t.check_constraint "supplier_url::text ~* '^https?://'::text", name: "parts_supplier_url_web"
    t.check_constraint "unit <> 0 OR quantity_on_hand = trunc(quantity_on_hand) AND reorder_threshold = trunc(reorder_threshold)", name: "parts_pieces_whole"
    t.check_constraint "unit = ANY (ARRAY[0, 1])", name: "parts_unit_known"
    t.check_constraint "unit_price_cents >= 0", name: "parts_unit_price_positive"
  end

  create_table "plan_parts", force: :cascade do |t|
    t.bigint "maintenance_plan_id", null: false
    t.decimal "quantity", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "part_id", null: false
    t.bigint "catalog_plan_part_id"
    t.index ["catalog_plan_part_id"], name: "index_plan_parts_on_catalog_plan_part_id"
    t.index ["maintenance_plan_id", "part_id"], name: "index_plan_parts_on_maintenance_plan_id_and_part_id", unique: true
    t.check_constraint "quantity > 0::numeric", name: "plan_parts_quantity_positive"
  end

  create_table "reminder_deliveries", force: :cascade do |t|
    t.bigint "maintenance_task_id", null: false
    t.integer "kind", null: false
    t.integer "days_before", default: 0, null: false
    t.datetime "sent_at", null: false
    t.index ["maintenance_task_id", "kind", "days_before"], name: "index_reminder_deliveries_idempotence", unique: true
    t.check_constraint "days_before >= 0", name: "reminder_deliveries_days_before_positive"
    t.check_constraint "kind = ANY (ARRAY[0, 1, 2])", name: "reminder_deliveries_kind_known"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "stock_movements", force: :cascade do |t|
    t.bigint "part_id", null: false
    t.bigint "intervention_id"
    t.integer "kind", null: false
    t.decimal "quantity", precision: 10, scale: 2, null: false
    t.date "occurred_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["intervention_id", "part_id"], name: "index_stock_movements_one_per_part_and_intervention", unique: true, where: "(intervention_id IS NOT NULL)"
    t.index ["intervention_id"], name: "index_stock_movements_on_intervention_id"
    t.index ["part_id"], name: "index_stock_movements_on_part_id"
    t.check_constraint "(kind = 1) = (intervention_id IS NOT NULL)", name: "stock_movements_consumption_has_intervention"
    t.check_constraint "kind <> 0 OR quantity > 0::numeric", name: "stock_movements_purchase_adds"
    t.check_constraint "kind <> 1 OR quantity < 0::numeric", name: "stock_movements_consumption_removes"
    t.check_constraint "kind = ANY (ARRAY[0, 1, 2])", name: "stock_movements_kind_known"
    t.check_constraint "quantity <> 0::numeric", name: "stock_movements_quantity_not_zero"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.string "time_zone", default: "Europe/Paris", null: false
    t.integer "reminder_days", default: [30, 7], null: false, array: true
    t.integer "hours_threshold_pct", default: 10, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "weekly_digest", default: false, null: false
    t.integer "theme", default: 0, null: false
    t.boolean "reminders_enabled", default: true, null: false
    t.date "weekly_digest_sent_on"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.check_constraint "hours_threshold_pct >= 1 AND hours_threshold_pct <= 100", name: "users_hours_threshold_pct_range"
    t.check_constraint "theme = ANY (ARRAY[0, 1, 2])", name: "users_theme_known"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "boats", "catalog_boat_models", on_delete: :nullify
  add_foreign_key "boats", "users"
  add_foreign_key "catalog_equipment_models", "catalog_boat_models", column: "boat_model_id", on_delete: :cascade
  add_foreign_key "catalog_equipment_models", "catalog_equipment_models", column: "parent_id", on_delete: :cascade
  add_foreign_key "catalog_maintenance_plans", "catalog_equipment_models", column: "equipment_model_id", on_delete: :cascade
  add_foreign_key "catalog_maintenance_plans", "catalog_products", column: "product_id", on_delete: :cascade
  add_foreign_key "catalog_plan_parts", "catalog_maintenance_plans", column: "maintenance_plan_id", on_delete: :cascade
  add_foreign_key "equipment", "boats"
  add_foreign_key "equipment", "catalog_equipment_models", on_delete: :nullify
  add_foreign_key "equipment", "catalog_products", on_delete: :nullify
  add_foreign_key "equipment", "equipment", column: ["boat_id", "parent_id"], primary_key: ["boat_id", "id"], name: "fk_equipment_parent_same_boat"
  add_foreign_key "equipment_parts", "equipment", on_delete: :cascade
  add_foreign_key "equipment_parts", "parts", on_delete: :cascade
  add_foreign_key "equipment_replacements", "catalog_products", column: "previous_catalog_product_id", on_delete: :nullify
  add_foreign_key "equipment_replacements", "equipment", on_delete: :cascade
  add_foreign_key "equipment_replacements", "interventions", on_delete: :cascade
  add_foreign_key "hour_meter_readings", "equipment"
  add_foreign_key "hour_meter_readings", "equipment_replacements", on_delete: :cascade
  add_foreign_key "hour_meter_readings", "interventions", on_delete: :cascade
  add_foreign_key "interventions", "boats"
  add_foreign_key "interventions", "equipment", column: ["boat_id", "equipment_id"], primary_key: ["boat_id", "id"], name: "fk_interventions_equipment_same_boat", on_delete: :cascade
  add_foreign_key "interventions", "maintenance_tasks", on_delete: :nullify
  add_foreign_key "maintenance_plans", "catalog_maintenance_plans", on_delete: :nullify
  add_foreign_key "maintenance_plans", "equipment"
  add_foreign_key "maintenance_tasks", "boats"
  add_foreign_key "maintenance_tasks", "equipment", column: ["boat_id", "equipment_id"], primary_key: ["boat_id", "id"], name: "fk_maintenance_tasks_equipment_same_boat", on_delete: :cascade
  add_foreign_key "maintenance_tasks", "maintenance_plans", column: ["equipment_id", "maintenance_plan_id"], primary_key: ["equipment_id", "id"], name: "fk_maintenance_tasks_plan_same_equipment", on_delete: :cascade
  add_foreign_key "parts", "boats", column: ["user_id", "boat_id"], primary_key: ["user_id", "id"], name: "fk_parts_boat_same_user", on_delete: :cascade
  add_foreign_key "parts", "users"
  add_foreign_key "plan_parts", "catalog_plan_parts", on_delete: :nullify
  add_foreign_key "plan_parts", "maintenance_plans"
  add_foreign_key "plan_parts", "parts"
  add_foreign_key "reminder_deliveries", "maintenance_tasks", on_delete: :cascade
  add_foreign_key "sessions", "users"
  add_foreign_key "stock_movements", "interventions", on_delete: :cascade
  add_foreign_key "stock_movements", "parts"
end
