module PartsHelper
  # "1 pièce", "5,5 L", "-1 pièce"
  def part_quantity(quantity, unit)
    number = number_with_precision(quantity, precision: 2, strip_insignificant_zeros: true)
    t("plan_parts.units.#{unit}", count: quantity.to_d.abs == 1 ? 1 : 2, quantity: number)
  end

  # Attributes of a quantity field for a part counted in +unit+: whole
  # pieces, liters to the hundredth. +positive+ when zero is not a quantity.
  # The quantity-unit controller follows a unit chosen in the form.
  def quantity_field_options(unit, positive: false)
    piece = unit.to_s != "liter"
    {
      min: positive ? (piece ? 1 : 0.01) : 0, step: piece ? 1 : 0.01, inputmode: piece ? "numeric" : "decimal",
      class: "input--data", data: { quantity_unit_target: "quantity", quantity_unit_positive: positive }
    }
  end

  # Value of a quantity field: 1 => "1", 5.5 => "5.5".
  def quantity_field_value(quantity)
    quantity&.to_d&.to_s("F")&.delete_suffix(".0")
  end

  # "+3 pièces", "−5,5 L": a stock movement, signed.
  def movement_quantity(movement)
    sign = movement.quantity.negative? ? "−" : "+"
    "#{sign}#{part_quantity(movement.quantity.abs, movement.part.unit)}"
  end

  # Manufacturers already entered on the owner's parts and equipment, for a datalist.
  def manufacturer_suggestions
    (Current.user.parts.where.not(manufacturer: nil).pluck(:manufacturer) +
      Equipment.where(boat: Current.user.boats).where.not(brand: nil).pluck(:brand))
      .uniq(&:downcase).sort_by(&:downcase)
  end

  # Where a part is kept: "Stock commun" or the boat it belongs to.
  def part_scope(part)
    part.boat ? part.boat.name : t("parts.common_stock")
  end

  # Common stock first, then each boat's parts, for a select.
  def part_options(parts)
    parts.group_by(&:boat).sort_by { |boat, _| boat ? [ 1, boat.name ] : [ 0, "" ] }.map do |boat, list|
      [ boat ? boat.name : t("parts.common_stock"), list.map { |part| [ part_option_label(part), part.id, { data: { unit: part.unit } } ] } ]
    end
  end

  def part_option_label(part)
    t("parts.option", name: part.name, quantity: part_quantity(part.quantity_on_hand, part.unit))
  end

  def unit_options
    Part.units.keys.map { |unit| [ Part.human_attribute_name("unit.#{unit}"), unit ] }
  end

  # "Réception", "Inventaire", or the intervention that used the part, linked.
  def movement_label(movement)
    return t("parts.movement.#{movement.kind}") unless movement.consumption?

    intervention = movement.intervention
    link_to t("parts.movement.consumption", title: intervention.title, boat: intervention.boat.name),
      boat_intervention_path(intervention.boat, intervention)
  end

  # Why a part is on the shopping list: "Manque 2,5 L pour Vidange huile
  # moteur (Alizé)", "Sous le seuil de 5 L".
  def shopping_note(entry)
    part = entry.part
    reasons = []
    if entry.shortfall.positive?
      tasks = entry.tasks.uniq.map { |task| t("parts.shopping.task", title: task.title, boat: task.boat.name) }.to_sentence
      reasons << t("parts.shopping.shortfall", quantity: part_quantity(entry.shortfall, part.unit), tasks: tasks)
    end
    reasons << t("parts.shopping.threshold", quantity: part_quantity(part.reorder_threshold, part.unit)) if entry.below_threshold?
    reasons.join(" · ")
  end
end
