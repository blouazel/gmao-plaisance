# The price of the new unit fitted by a replacement (a winch, an engine),
# apart from the labor and from the parts taken from the stock.
class AddEquipmentPriceToInterventions < ActiveRecord::Migration[8.1]
  def change
    add_column :interventions, :equipment_price_cents, :integer
    add_check_constraint :interventions, "equipment_price_cents >= 0", name: "interventions_equipment_price_positive"
  end
end
