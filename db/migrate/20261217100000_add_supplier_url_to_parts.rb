class AddSupplierUrlToParts < ActiveRecord::Migration[8.1]
  def change
    add_column :parts, :supplier_url, :string, limit: 2000
    # Rendered as a link: only web addresses, never javascript: or data:.
    add_check_constraint :parts, "supplier_url ~* '^https?://'", name: "parts_supplier_url_web"
  end
end
