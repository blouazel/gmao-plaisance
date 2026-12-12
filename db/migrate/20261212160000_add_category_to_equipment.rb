class AddCategoryToEquipment < ActiveRecord::Migration[8.1]
  def change
    add_column :equipment, :category, :integer
    add_check_constraint :equipment, "category BETWEEN 0 AND 12", name: "equipment_category_known"
  end
end
