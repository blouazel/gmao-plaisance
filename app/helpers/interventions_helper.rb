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

  # The "Opération" select of a new intervention: the open tasks of the
  # boat, most urgent first, then "Autre (non prévue)". Each task carries the
  # equipment it applies to (its own and everything below it), so that the
  # operations controller lists only those of the chosen equipment.
  def operation_options(boat, selected)
    below = boat.equipment.group_by(&:parent_id)
    subtree = ->(id) { [ id, *Array(below[id]).flat_map { |child| subtree.(child.id) } ] }
    tasks = open_tasks(boat).map do |task|
      data = { title: task.title, equipment: task.equipment.display_name, equipment_ids: subtree.(task.equipment_id).to_json }
      [ task.title, task.id, { data: data } ]
    end
    options_for_select(tasks + [ [ t("boats.interventions.form.unplanned"), "" ] ], selected.to_s)
  end

  # Open tasks of a boat, most urgent first.
  def open_tasks(boat)
    @open_tasks ||= {}
    @open_tasks[boat.id] ||= MaintenanceTask.by_urgency(boat.maintenance_tasks.for_schedule.includes(maintenance_plan: { plan_parts: :part }).to_a)
  end
end
