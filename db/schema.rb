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

ActiveRecord::Schema[8.1].define(version: 2026_12_12_160000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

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
    t.index ["user_id"], name: "index_boats_on_user_id"
    t.check_constraint "kind = ANY (ARRAY[0, 1])", name: "boats_kind_known"
    t.check_constraint "length_m > 0::numeric", name: "boats_length_m_positive"
    t.check_constraint "year >= 1850 AND year <= 2200", name: "boats_year_range"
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
    t.index ["boat_id", "id"], name: "index_equipment_on_boat_id_and_id", unique: true
    t.index ["boat_id", "parent_id", "position"], name: "index_equipment_on_boat_id_and_parent_id_and_position"
    t.check_constraint "category >= 0 AND category <= 12", name: "equipment_category_known"
    t.check_constraint "parent_id <> id", name: "equipment_not_own_parent"
    t.check_constraint "side = ANY (ARRAY[0, 1, 2])", name: "equipment_side_known"
  end

  create_table "hour_meter_readings", force: :cascade do |t|
    t.bigint "equipment_id", null: false
    t.date "read_on", null: false
    t.integer "hours", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["equipment_id", "read_on", "hours"], name: "index_hour_meter_readings_chronology"
    t.check_constraint "hours >= 0", name: "hour_meter_readings_hours_positive"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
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
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.check_constraint "hours_threshold_pct >= 1 AND hours_threshold_pct <= 100", name: "users_hours_threshold_pct_range"
  end

  add_foreign_key "boats", "users"
  add_foreign_key "equipment", "boats"
  add_foreign_key "equipment", "equipment", column: ["boat_id", "parent_id"], primary_key: ["boat_id", "id"], name: "fk_equipment_parent_same_boat"
  add_foreign_key "hour_meter_readings", "equipment"
  add_foreign_key "sessions", "users"
end
