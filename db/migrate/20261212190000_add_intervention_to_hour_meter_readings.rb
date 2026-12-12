# The reading an intervention adds to the meter follows it: corrected with it,
# removed with it.
class AddInterventionToHourMeterReadings < ActiveRecord::Migration[8.1]
  def change
    add_reference :hour_meter_readings, :intervention, foreign_key: { on_delete: :cascade }, index: { unique: true }
  end
end
