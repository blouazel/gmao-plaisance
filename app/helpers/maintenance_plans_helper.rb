module MaintenancePlansHelper
  # "tous les 12 mois ou 200 h", "tous les mois", "à l'hivernage"
  def plan_frequency(plan)
    return t("maintenance_plans.frequency.season.#{plan.season}") if plan.seasonal?

    parts = []
    parts << t("maintenance_plans.frequency.months", count: plan.interval_months) if plan.interval_months
    parts << format_hours(plan.interval_hours) if plan.interval_hours
    t("maintenance_plans.frequency.every", interval: parts.join(t("maintenance_plans.frequency.or")))
  end

  # "1 pièce", "5,5 L"
  def plan_part_quantity(part)
    quantity = number_with_precision(part.quantity, precision: 2, strip_insignificant_zeros: true)
    t("plan_parts.units.#{part.unit}", count: part.quantity.to_f == 1 ? 1 : 2, quantity: quantity)
  end

  # "20 novembre 2025 à 1 000 h": what the task is counted from.
  def task_baseline(task)
    return unless task.baseline_on || task.baseline_hours

    date = l(task.baseline_on, format: :long) if task.baseline_on
    hours = format_hours(task.baseline_hours) if task.baseline_hours
    date && hours ? t("maintenance_tasks.baseline", date: date, hours: hours) : date || hours
  end
end
