module Gb
  # Ligne du journal d'interventions (gb-entry) : date en colonne, titre,
  # contexte (« Moteur bâbord · Moi ») et coût (main d'œuvre et prix de
  # l'équipement d'un remplacement). La ligne
  # entière est un lien vers la fiche de l'intervention.
  #
  #   render Gb::LogEntryComponent.new(intervention: intervention)
  #   render Gb::LogEntryComponent.new(intervention: intervention, show_equipment: false)
  class LogEntryComponent < ViewComponent::Base
    def initialize(intervention:, show_equipment: true)
      @intervention, @show_equipment = intervention, show_equipment
    end

    def call
      link_to helpers.boat_intervention_path(@intervention.boat_id, @intervention), class: "gb-entry" do
        safe_join([ date, body, cost ].compact)
      end
    end

    private
      def date
        performed_on = @intervention.performed_on
        tag.span(class: "gb-entry__date") do
          safe_join([
            tag.span(performed_on.day, class: "gb-entry__day", aria: { hidden: true }),
            tag.span(l(performed_on, format: :short_month), class: "gb-entry__month", aria: { hidden: true }),
            tag.span(l(performed_on, format: :long), class: "visually-hidden")
          ])
        end
      end

      def body
        tag.span(class: "gb-entry__body") do
          safe_join([ tag.span(@intervention.title, class: "gb-entry__title"), tag.span(meta, class: "gb-entry__meta") ])
        end
      end

      def meta
        [ (@intervention.equipment.display_name if @show_equipment), helpers.performed_by_label(@intervention) ].compact.join(" · ")
      end

      def cost
        return unless @intervention.cost_cents&.positive?

        tag.span(helpers.format_money(@intervention.cost_cents), class: "gb-entry__cost")
      end
  end
end
