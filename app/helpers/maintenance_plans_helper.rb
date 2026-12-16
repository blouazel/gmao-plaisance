module MaintenancePlansHelper
  # "tous les 6 mois ou 200 h", "tous les 3 ans", "tous les mois", "à l'hivernage"
  def plan_frequency(plan)
    return t("maintenance_plans.frequency.season.#{plan.season}") if plan.seasonal?

    parts = []
    parts << plan_calendar_interval(plan.interval_months) if plan.interval_months
    parts << format_hours(plan.interval_hours) if plan.interval_hours
    t("maintenance_plans.frequency.every", interval: parts.join(t("maintenance_plans.frequency.or")))
  end

  # "3 ans" from two whole years on, months otherwise ("12 mois", "18 mois").
  def plan_calendar_interval(months)
    if MaintenancePlan.interval_unit_for(months) == "years"
      t("maintenance_plans.frequency.years", count: months / 12)
    else
      t("maintenance_plans.frequency.months", count: months)
    end
  end

  # "1 pièce", "5,5 L"
  def plan_part_quantity(plan_part)
    part_quantity(plan_part.quantity, plan_part.unit)
  end

  # "20 novembre 2025 à 1 000 h": what the task is counted from.
  def task_baseline(task)
    return unless task.baseline_on || task.baseline_hours

    date = l(task.baseline_on, format: :long) if task.baseline_on
    hours = format_hours(task.baseline_hours) if task.baseline_hours
    date && hours ? t("maintenance_tasks.baseline", date: date, hours: hours) : date || hours
  end
end
