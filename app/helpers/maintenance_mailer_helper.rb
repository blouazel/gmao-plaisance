# Inline styles for the emails: mail clients ignore the app's stylesheet.
# Colours come from design/tokens.json (light theme).
module MaintenanceMailerHelper
  PILL_COLORS = {
    overdue: %w[#a3361a #fdece7],
    due_soon: %w[#7a5000 #fef4dc],
    upcoming: %w[#3a4756 #e4e9ef]
  }.freeze

  # The task's status in words ("En retard · 22 j"), coloured like the app's pill.
  def mail_status_pill(task, today:)
    deadline = task.deadline(today: today)
    color, background = PILL_COLORS.fetch(deadline.status)
    tag.span(Gb::StatusPillComponent.label_for(deadline),
      style: "display:inline-block;padding:2px 10px;border-radius:999px;font-size:13px;font-weight:600;" \
             "white-space:nowrap;color:#{color};background:#{background}")
  end

  # "Moteur bâbord · tous les 12 mois ou 200 h"
  def mail_task_context(task, show_boat: true)
    [
      (task.boat.name if show_boat),
      task.equipment.display_name,
      (task.maintenance_plan ? plan_frequency(task.maintenance_plan) : t("gb.task_row.corrective"))
    ].compact.join(" · ")
  end

  # The task's status in plain text, for the text part.
  def mail_status_text(task, today:)
    Gb::StatusPillComponent.label_for(task.deadline(today: today))
  end
end
