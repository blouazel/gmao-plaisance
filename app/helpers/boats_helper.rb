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

  # Options for the "Équipement parent" select, indented to show the tree.
  def equipment_parent_options(equipment)
    equipment_tree_options(equipment.possible_parents)
  end

  # Options for a select of equipment, indented to show the tree.
  def equipment_tree_options(candidates)
    by_parent = candidates.group_by(&:parent_id)
    walk = lambda do |parent_id, depth|
      Array(by_parent[parent_id]).flat_map do |item|
        [ [ "#{"— " * depth}#{item.display_name}", item.id ] ] + walk.call(item.id, depth + 1)
      end
    end
    walk.call(nil, 0)
  end

  # Day and month of a season date (the year is not asked: it is always 2000).
  def season_date_fields(form, attribute)
    date = form.object.public_send(attribute)
    id = "#{form.object_name}_#{attribute}"
    tag.div(class: "field") do
      safe_join([
        tag.span(Boat.human_attribute_name(attribute), class: "field__label", id: "#{id}_label"),
        tag.div(class: "field-row") do
          safe_join([
            select_day(date, { prefix: form.object_name, field_name: "#{attribute}(3i)" },
              id: "#{id}_3i", aria: { labelledby: "#{id}_label #{id}_3i_label" }),
            select_month(date, { prefix: form.object_name, field_name: "#{attribute}(2i)" },
              id: "#{id}_2i", aria: { labelledby: "#{id}_label #{id}_2i_label" })
          ])
        end,
        tag.span(t("boats.form.day"), id: "#{id}_3i_label", class: "visually-hidden"),
        tag.span(t("boats.form.month"), id: "#{id}_2i_label", class: "visually-hidden"),
        hidden_field_tag("#{form.object_name}[#{attribute}(1i)]", Boat::SEASON_YEAR, id: nil)
      ])
    end
  end
end
