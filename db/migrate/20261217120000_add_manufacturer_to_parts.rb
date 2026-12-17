class AddManufacturerToParts < ActiveRecord::Migration[8.1]
  def change
    add_column :parts, :manufacturer, :string
  end
end
