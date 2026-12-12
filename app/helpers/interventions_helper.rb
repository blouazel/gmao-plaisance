module InterventionsHelper
  # 12050 => "120,50 €", nil => nil
  def format_money(cents)
    number_to_currency(cents / 100.0) if cents
  end

  # "10 décembre 2027 ou 1 450 h": when a task falls due.
  def task_due(task)
    [
      (l(task.due_on, format: :long) if task.due_on),
      (format_hours(task.due_hours) if task.due_hours)
    ].compact.join(t("maintenance_tasks.or")).presence || t("maintenance_tasks.no_due")
  end

  # "Moi", "Chantier du port (professionnel)"
  def performed_by_label(intervention)
    label = Intervention.human_attribute_name("performed_by.#{intervention.performed_by}")
    intervention.professional? && intervention.provider_name ? t("interventions.provider", name: intervention.provider_name) : label
  end

  # Open tasks of a boat for the "closes the task" select, grouped by equipment.
  def open_task_options(boat, selected)
    tasks = MaintenanceTask.by_urgency(boat.maintenance_tasks.for_schedule.to_a)
    groups = tasks.group_by(&:equipment).map do |equipment, list|
      [ equipment.display_name, list.map { |task| [ task.title, task.id, { data: { title: task.title } } ] } ]
    end
    grouped_options_for_select(groups, selected)
  end
end
