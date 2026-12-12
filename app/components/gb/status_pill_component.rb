module Gb
  # Badge de statut d'une tâche (gb-pill). La couleur est toujours doublée
  # d'un mot et d'un délai : « En retard · 6 j », « Dans 12 j », « 15 mars ».
  #
  #   render Gb::StatusPillComponent.new(status: :overdue, label: "En retard · 6 j")
  #   render Gb::StatusPillComponent.for_task(task)
  class StatusPillComponent < ViewComponent::Base
    TONES = { "overdue" => :danger, "due_soon" => :warning, "upcoming" => :neutral, "done" => :success, "cancelled" => :neutral }.freeze

    def self.for_task(task, today: nil)
      return new(status: task.state, label: I18n.t("gb.status_pill.#{task.state}")) unless task.open?

      deadline = task.deadline(today: today)
      new(status: deadline.status, label: label_for(deadline))
    end

    def self.label_for(deadline)
      part = deadline.driver or return I18n.t("gb.status_pill.no_due")

      case [ deadline.status, part.unit ]
      in [ :overdue, :date ] then I18n.t("gb.status_pill.overdue_days", count: -part.left)
      in [ :overdue, :hours ] then I18n.t("gb.status_pill.overdue_hours", hours: HourMeterReading.format_hours(-part.left))
      in [ :due_soon, :date ] then part.left.zero? ? I18n.t("gb.status_pill.today") : I18n.t("gb.status_pill.in_days", count: part.left)
      in [ :due_soon, :hours ] then I18n.t("gb.status_pill.in_hours", hours: HourMeterReading.format_hours(part.left))
      in [ :upcoming, :date ] then I18n.l(part.due, format: part.due.year == deadline.today.year ? :day_month : :long)
      in [ :upcoming, :hours ] then I18n.t("gb.status_pill.at_hours", hours: HourMeterReading.format_hours(part.due))
      end
    end

    def initialize(status:, label:)
      @tone, @label = TONES.fetch(status.to_s), label
    end

    def call
      tag.span(@label, class: "gb-pill gb-pill--#{@tone}")
    end
  end
end
