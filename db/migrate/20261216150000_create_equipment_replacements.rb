# The replacement of an equipment by another unit (a winch by another
# model): the log keeps what was there before, and the readings of a meter
# that was replaced with it stay with the old unit.
class CreateEquipmentReplacements < ActiveRecord::Migration[8.1]
  def change
    create_table :equipment_replacements do |t|
      t.references :equipment, null: false, foreign_key: { on_delete: :cascade }
      t.references :intervention, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.string :previous_brand
      t.string :previous_model_ref
      t.string :previous_serial_number
      t.date :previous_installed_on
      t.references :previous_catalog_product, foreign_key: { to_table: :catalog_products, on_delete: :nullify }
      # Last reading of the old meter, when a new one starts lower.
      t.integer :previous_hours
      t.string :brand
      t.string :model_ref
      t.string :serial_number
      t.timestamps
      t.check_constraint "previous_hours >= 0", name: "equipment_replacements_previous_hours_positive"
    end

    add_reference :hour_meter_readings, :equipment_replacement, foreign_key: { on_delete: :cascade }
  end
end
