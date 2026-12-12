# A corrective task is a reported fault: what is wrong and how urgent it is.
class AddFaultDetailsToMaintenanceTasks < ActiveRecord::Migration[8.1]
  def change
    add_column :maintenance_tasks, :description, :text
    add_column :maintenance_tasks, :priority, :integer, null: false, default: 1
    add_check_constraint :maintenance_tasks, "priority IN (0, 1, 2)", name: "maintenance_tasks_priority_known"
  end
end
