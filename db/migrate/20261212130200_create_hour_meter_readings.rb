class CreateHourMeterReadings < ActiveRecord::Migration[8.1]
  def change
    create_table :hour_meter_readings do |t|
      t.references :equipment, null: false, foreign_key: true, index: false
      t.date :read_on, null: false
      t.integer :hours, null: false

      t.timestamps
    end

    add_index :hour_meter_readings, [ :equipment_id, :read_on, :hours ], name: "index_hour_meter_readings_chronology"
    add_check_constraint :hour_meter_readings, "hours >= 0", name: "hour_meter_readings_hours_positive"
  end
end
