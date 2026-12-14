class AddThemeToUsers < ActiveRecord::Migration[8.1]
  def change
    # 0 auto (follows prefers-color-scheme), 1 light, 2 dark.
    add_column :users, :theme, :integer, default: 0, null: false
    add_check_constraint :users, "theme IN (0, 1, 2)", name: "users_theme_known"
  end
end
