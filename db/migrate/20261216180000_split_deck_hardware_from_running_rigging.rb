# "Gréement courant et accastillage" becomes two systems: "Gréement courant"
# (halyards, sheets, reefing lines…) and "Accastillage" (winches, clutches,
# blocks, cleats, tracks, furler), a new category.
#
# On boats created from the sailboat template, the deck hardware items move,
# with everything under them, to a new "Accastillage" system placed right
# after the running rigging. They keep their ids, so their interventions,
# plans, tasks and documents follow them. Items the owner added directly
# under the running rigging stay there, and so does any category the owner
# chose for an item.
#
# The template's own item is created here so the new systems are linked to
# it; catalog:load then moves the template's items under it.
class SplitDeckHardwareFromRunningRigging < ActiveRecord::Migration[8.1]
  RUNNING_RIGGING = 2
  DECK_HARDWARE = 13
  OLD_NAME = "Gréement courant et accastillage"
  NEW_NAME = "Gréement courant"
  DECK_HARDWARE_NAME = "Accastillage"
  # In the order of the template.
  DECK_HARDWARE_KEYS = %w[winches clutches blocks cleats genoa_tracks mainsheet_traveller furler].freeze
  CATEGORY_TABLES = { catalog_equipment_models: "catalog_equipment_models_category_known", equipment: "equipment_category_known" }.freeze

  def up
    allow_categories_up_to DECK_HARDWARE

    template_items("running_rigging").each do |running_rigging|
      deck_hardware = create_template_item(running_rigging)
      template_roots(running_rigging["id"]).each { |root| split(root, deck_hardware) }
    end
  end

  def down
    template_items("deck_hardware").each do |deck_hardware|
      running_rigging = template_item(deck_hardware["boat_model_id"], "running_rigging")
      template_roots(deck_hardware["id"]).each { |root| merge(root, running_rigging) } if running_rigging
      execute <<~SQL
        UPDATE catalog_equipment_models SET parent_id = #{running_rigging ? running_rigging["id"] : "NULL"}
        WHERE parent_id = #{deck_hardware["id"]}
      SQL
      execute "DELETE FROM catalog_equipment_models WHERE id = #{deck_hardware["id"]}"
    end
    execute "UPDATE catalog_equipment_models SET name = #{quote(OLD_NAME)} WHERE key = 'running_rigging' AND name = #{quote(NEW_NAME)}"
    execute "UPDATE equipment SET category = #{RUNNING_RIGGING} WHERE category = #{DECK_HARDWARE}"

    allow_categories_up_to DECK_HARDWARE - 1
  end

  private
    def allow_categories_up_to(max)
      CATEGORY_TABLES.each do |table, name|
        remove_check_constraint table, name: name
        add_check_constraint table, "category >= 0 AND category <= #{max}", name: name
      end
    end

    def template_items(key)
      select_all("SELECT * FROM catalog_equipment_models WHERE key = #{quote(key)} AND parent_id IS NULL ORDER BY id").to_a
    end

    def template_item(boat_model_id, key)
      select_one("SELECT * FROM catalog_equipment_models WHERE boat_model_id = #{boat_model_id} AND key = #{quote(key)}")
    end

    # The systems of the boats copied from a template item.
    def template_roots(item_id)
      select_all(<<~SQL).to_a
        SELECT id, boat_id, name, position FROM equipment
        WHERE catalog_equipment_model_id = #{item_id} AND parent_id IS NULL ORDER BY id
      SQL
    end

    def create_template_item(running_rigging)
      template_item(running_rigging["boat_model_id"], "deck_hardware") || select_one(<<~SQL)
        INSERT INTO catalog_equipment_models (boat_model_id, key, name, category, position, created_at, updated_at)
        VALUES (#{running_rigging["boat_model_id"]}, 'deck_hardware', #{quote(DECK_HARDWARE_NAME)}, #{DECK_HARDWARE},
          #{running_rigging["position"]} + 1, now(), now())
        RETURNING *
      SQL
    end

    def split(root, deck_hardware)
      execute "UPDATE equipment SET name = #{quote(NEW_NAME)} WHERE id = #{root["id"]} AND name = #{quote(OLD_NAME)}"

      moved = select_rows(<<~SQL).sort_by { |_id, key| DECK_HARDWARE_KEYS.index(key) }.map(&:first)
        SELECT equipment.id, catalog_equipment_models.key FROM equipment
        JOIN catalog_equipment_models ON catalog_equipment_models.id = equipment.catalog_equipment_model_id
        WHERE equipment.parent_id = #{root["id"]} AND catalog_equipment_models.key IN (#{DECK_HARDWARE_KEYS.map { quote(it) }.join(", ")})
      SQL
      return if moved.empty?

      execute <<~SQL
        UPDATE equipment SET position = position + 1
        WHERE boat_id = #{root["boat_id"]} AND parent_id IS NULL AND position > #{root["position"]}
      SQL
      system_id = select_value(<<~SQL)
        INSERT INTO equipment (boat_id, name, category, position, catalog_equipment_model_id, created_at, updated_at)
        VALUES (#{root["boat_id"]}, #{quote(DECK_HARDWARE_NAME)}, #{DECK_HARDWARE}, #{root["position"]} + 1,
          #{deck_hardware["id"]}, now(), now())
        RETURNING id
      SQL
      moved.each_with_index do |id, position|
        execute "UPDATE equipment SET parent_id = #{system_id}, position = #{position} WHERE id = #{id}"
      end
      recategorize system_id, from: RUNNING_RIGGING, to: DECK_HARDWARE
    end

    # Back under the running rigging of the same boat, after its own items.
    # The emptied system goes, unless it carries history of its own.
    def merge(root, running_rigging)
      target = select_one(<<~SQL) or return
        SELECT id, name FROM equipment
        WHERE boat_id = #{root["boat_id"]} AND parent_id IS NULL AND catalog_equipment_model_id = #{running_rigging["id"]}
        ORDER BY id LIMIT 1
      SQL

      recategorize root["id"], from: DECK_HARDWARE, to: RUNNING_RIGGING
      offset = select_value("SELECT COALESCE(MAX(position) + 1, 0) FROM equipment WHERE parent_id = #{target["id"]}")
      execute "UPDATE equipment SET parent_id = #{target["id"]}, position = position + #{offset} WHERE parent_id = #{root["id"]}"
      execute "UPDATE equipment SET name = #{quote(OLD_NAME)} WHERE id = #{target["id"]} AND name = #{quote(NEW_NAME)}"
      execute "DELETE FROM equipment WHERE id = #{root["id"]} AND #{no_history_sql(root["id"])}"
    end

    # The system and everything under it, still in the +from+ category.
    def recategorize(system_id, from:, to:)
      execute <<~SQL
        WITH RECURSIVE tree AS (
          SELECT id FROM equipment WHERE id = #{system_id}
          UNION ALL
          SELECT equipment.id FROM equipment JOIN tree ON equipment.parent_id = tree.id
        )
        UPDATE equipment SET category = #{to} WHERE id IN (SELECT id FROM tree) AND category = #{from}
      SQL
    end

    def no_history_sql(id)
      %w[interventions maintenance_plans maintenance_tasks equipment_replacements hour_meter_readings].map { |table|
        "NOT EXISTS (SELECT 1 FROM #{table} WHERE equipment_id = #{id})"
      }.push("NOT EXISTS (SELECT 1 FROM active_storage_attachments WHERE record_type = 'Equipment' AND record_id = #{id})").join(" AND ")
    end
end
