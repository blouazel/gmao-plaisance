module Gb
  # Carte du compteur d'heures d'un équipement (gb-hours) : dernière valeur
  # relevée et bouton « Relever les heures ». La progression vers la prochaine
  # échéance en heures arrivera avec les plans d'entretien.
  #
  #   render Gb::HourMeterComponent.new(equipment: engine)
  class HourMeterComponent < ViewComponent::Base
    def initialize(equipment:)
      @equipment = equipment
      @reading = equipment.latest_reading
    end

    def call
      tag.section(class: "gb-hours", aria: { labelledby: title_id }) do
        safe_join([ top, status_line, record_button ])
      end
    end

    private
      def top
        tag.div(class: "gb-hours__top") do
          safe_join([
            tag.h3(title, id: title_id, class: "gb-hours__eq"),
            tag.div(value, class: "gb-hours__v")
          ])
        end
      end

      def title
        [ @equipment.display_name, @equipment.make_and_model ].compact.join(" · ")
      end

      def value
        @reading ? HourMeterReading.format_hours(@reading.hours) : "—"
      end

      def status_line
        text = if @reading
          t("gb.hour_meter.read_on", date: l(@reading.read_on, format: :long))
        else
          t("gb.hour_meter.no_reading")
        end
        tag.div(text, class: "gb-hours__next")
      end

      def record_button
        render Gb::ButtonComponent.new(href: helpers.new_boat_equipment_hour_meter_reading_path(@equipment.boat, @equipment),
          aria: { label: t("gb.hour_meter.record_for", equipment: @equipment.display_name) }).with_content(t("gb.hour_meter.record"))
      end

      def title_id
        "hour-meter-#{@equipment.id}"
      end
  end
end
