module Gb
  # Carte du compteur d'heures d'un équipement (gb-hours) : dernière valeur
  # relevée, prochaine échéance en heures et progression vers elle depuis la
  # dernière intervention, bouton « Relever les heures ».
  #
  #   render Gb::HourMeterComponent.new(equipment: engine)
  #   render Gb::HourMeterComponent.new(equipment: engine, show_boat: true)
  #   render Gb::HourMeterComponent.new(equipment: engine, heading: :h2) # seule sous le titre de page
  class HourMeterComponent < ViewComponent::Base
    def initialize(equipment:, show_boat: false, heading: :h3)
      @equipment, @show_boat, @heading = equipment, show_boat, heading
      @reading = equipment.latest_reading
      @task = equipment.maintenance_tasks.select { |task| task.open? && task.due_hours }.min_by(&:due_hours)
    end

    def call
      tag.section(class: "gb-hours", aria: { labelledby: title_id }) do
        safe_join([ top, next_due, rail, read_on, record_button ].compact)
      end
    end

    private
      def top
        tag.div(class: "gb-hours__top") do
          safe_join([
            content_tag(@heading, title, id: title_id, class: "gb-hours__eq"),
            tag.div(value, class: "gb-hours__v")
          ])
        end
      end

      def title
        [ (@equipment.boat.name if @show_boat), @equipment.display_name, @equipment.make_and_model ].compact.join(" · ")
      end

      def value
        @reading ? HourMeterReading.format_hours(@reading.hours) : "—"
      end

      def next_due
        return unless @task

        left = @task.due_hours - @task.current_hours
        key = left.negative? ? "gb.hour_meter.next_overdue" : "gb.hour_meter.next_due"
        tag.div(t(key, task: @task.title, due: format(@task.due_hours), left: format(left.abs)), class: "gb-hours__next")
      end

      # Share of the interval used since the last operation.
      def rail
        return unless @task && @task.baseline_hours && @task.due_hours > @task.baseline_hours

        used = (@task.current_hours - @task.baseline_hours).fdiv(@task.due_hours - @task.baseline_hours)
        percent = (used.clamp(0, 1) * 100).round
        tag.div(class: "gb-hours__rail", role: "progressbar", aria: { label: t("gb.hour_meter.progress", task: @task.title),
          valuemin: 0, valuemax: 100, valuenow: percent }) do
          tag.div(class: "gb-hours__bar", style: "width: #{percent}%")
        end
      end

      def read_on
        text = @reading ? t("gb.hour_meter.read_on", date: l(@reading.read_on, format: :long)) : t("gb.hour_meter.no_reading")
        tag.div(text, class: "gb-hours__read")
      end

      def record_button
        render Gb::ButtonComponent.new(href: helpers.new_boat_equipment_hour_meter_reading_path(@equipment.boat, @equipment),
          aria: { label: t("gb.hour_meter.record_for", equipment: @equipment.display_name) }).with_content(t("gb.hour_meter.record"))
      end

      def format(hours) = HourMeterReading.format_hours(hours)

      def title_id
        "hour-meter-#{@equipment.id}"
      end
  end
end
