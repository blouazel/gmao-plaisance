# Parts counted by the piece now have whole quantities; liters keep their
# decimals. Rounds what was entered with a fraction (half away from zero):
# stock movements, then the stock that sums them, reorder thresholds and plan
# quantities. A movement or a plan quantity rounded to zero becomes one piece,
# so that nothing recorded disappears. Each change is reported in the log.
# There is no going back to the fractions.
class CountPiecesInWholeUnits < ActiveRecord::Migration[8.1]
  PIECE = 0

  def up
    report "stock movements", <<~SQL
      UPDATE stock_movements SET quantity = CASE WHEN round(quantity) = 0 THEN sign(quantity) ELSE round(quantity) END, updated_at = now()
      FROM parts WHERE parts.id = stock_movements.part_id AND parts.unit = #{PIECE} AND quantity <> trunc(quantity)
    SQL
    report "stocks", <<~SQL
      UPDATE parts SET quantity_on_hand = totals.quantity, updated_at = now()
      FROM (SELECT parts.id, COALESCE(sum(stock_movements.quantity), 0) AS quantity
            FROM parts LEFT JOIN stock_movements ON stock_movements.part_id = parts.id
            WHERE parts.unit = #{PIECE} GROUP BY parts.id) totals
      WHERE parts.id = totals.id AND parts.quantity_on_hand <> totals.quantity
    SQL
    report "reorder thresholds", <<~SQL
      UPDATE parts SET reorder_threshold = round(reorder_threshold), updated_at = now()
      WHERE unit = #{PIECE} AND reorder_threshold <> trunc(reorder_threshold)
    SQL
    report "plan quantities", <<~SQL
      UPDATE plan_parts SET quantity = greatest(round(quantity), 1), updated_at = now()
      FROM parts WHERE parts.id = plan_parts.part_id AND parts.unit = #{PIECE} AND quantity <> trunc(quantity)
    SQL
    report "catalog plan quantities", <<~SQL
      UPDATE catalog_plan_parts SET quantity = greatest(round(quantity), 1), updated_at = now()
      WHERE unit = #{PIECE} AND quantity <> trunc(quantity)
    SQL

    add_check_constraint :parts, "unit <> #{PIECE} OR (quantity_on_hand = trunc(quantity_on_hand) AND reorder_threshold = trunc(reorder_threshold))",
      name: "parts_pieces_whole"
    add_check_constraint :catalog_plan_parts, "unit <> #{PIECE} OR quantity = trunc(quantity)", name: "catalog_plan_parts_pieces_whole"
  end

  def down
    # The rounded quantities stay: only the constraints go.
    remove_check_constraint :catalog_plan_parts, name: "catalog_plan_parts_pieces_whole"
    remove_check_constraint :parts, name: "parts_pieces_whole"
  end

  private
    def report(what, sql)
      count = exec_update(sql)
      say "#{count} #{what} rounded to whole pieces", true
    end
end
