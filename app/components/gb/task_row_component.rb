module Gb
  # Ligne d'une tâche d'entretien (gb-task) : titre, contexte
  # (« Moteur bâbord · tous les 12 mois ou 200 h ») et badge de statut.
  # La ligne entière est un lien vers la fiche de la tâche.
  #
  #   render Gb::TaskRowComponent.new(task: task, show_boat: true)
  class TaskRowComponent < ViewComponent::Base
    def initialize(task:, show_boat: false, today: nil)
      @task, @show_boat, @today = task, show_boat, today
    end

    def call
      link_to helpers.boat_maintenance_task_path(@task.boat, @task), class: "gb-task" do
        safe_join([
          tag.span(class: "gb-task__body") do
            safe_join([ tag.span(@task.title, class: "gb-task__title"), tag.span(meta, class: "gb-task__meta") ])
          end,
          render(Gb::StatusPillComponent.for_task(@task, today: @today))
        ])
      end
    end

    private
      def meta
        [
          (@task.boat.name if @show_boat),
          @task.equipment.display_name,
          (@task.maintenance_plan ? helpers.plan_frequency(@task.maintenance_plan) : t("gb.task_row.corrective")),
          (t("gb.task_row.high_priority") if @task.corrective? && @task.priority_high?)
        ].compact.join(" · ")
      end
  end
end
