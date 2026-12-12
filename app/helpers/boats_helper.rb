module BoatsHelper
  # "Voilier · Bavaria 34 · 2008 · 10,4 m"
  def boat_summary(boat)
    [
      Boat.human_attribute_name("kind.#{boat.kind}"),
      [ boat.builder, boat.model_label ].compact.join(" ").presence,
      boat.year,
      (t("units.meters", value: number_with_precision(boat.length_m, strip_insignificant_zeros: true)) if boat.length_m)
    ].compact.join(" · ")
  end

  # Options for the "Rangé dans" select, indented to show the tree.
  def equipment_parent_options(equipment)
    candidates = equipment.possible_parents
    by_parent = candidates.group_by(&:parent_id)
    walk = lambda do |parent_id, depth|
      Array(by_parent[parent_id]).flat_map do |item|
        [ [ "#{"— " * depth}#{item.display_name}", item.id ] ] + walk.call(item.id, depth + 1)
      end
    end
    walk.call(nil, 0)
  end
end
