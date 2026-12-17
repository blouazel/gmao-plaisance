# Only a system (an item without parent) now chooses its category: every item
# under it takes the system's. Aligns the items whose category differed, or
# was left empty. There is no going back to the categories chosen before.
class AlignEquipmentCategoriesOnTheirSystem < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      WITH RECURSIVE tree AS (
        SELECT id, category AS system_category FROM equipment WHERE parent_id IS NULL
        UNION ALL
        SELECT equipment.id, tree.system_category FROM equipment JOIN tree ON equipment.parent_id = tree.id
      )
      UPDATE equipment SET category = tree.system_category, updated_at = now()
      FROM tree
      WHERE equipment.id = tree.id AND equipment.category IS DISTINCT FROM tree.system_category
    SQL
  end

  def down
    # Nothing to undo: the aligned categories stay valid.
  end
end
