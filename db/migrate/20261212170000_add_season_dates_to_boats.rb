# Wintering and recommissioning dates of a boat. Only the day and the month
# matter: the year is always stored as 2000 (a leap year, so 29 February fits).
class AddSeasonDatesToBoats < ActiveRecord::Migration[8.1]
  def change
    add_column :boats, :wintering_on, :date, null: false, default: "2000-10-15"
    add_column :boats, :recommissioning_on, :date, null: false, default: "2000-04-01"
  end
end
