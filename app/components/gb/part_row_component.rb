module Gb
  # Ligne d'une pièce du stock (gb-task) : nom, contexte (« Stock commun ·
  # Garage · Yanmar · réf. 119305-35151 ») et badge de stock. Le badge dit toujours la
  # quantité en toutes lettres, la couleur ne fait que la doubler :
  # « Épuisé · 0 pièce », « Sous le seuil · 3 L », « 2 pièces ».
  #
  #   render Gb::PartRowComponent.new(part: part)
  #   render Gb::PartRowComponent.new(part: part, note: "Manque 2,5 L pour Vidange")
  #   render Gb::PartRowComponent.new(part: part, show_scope: false) # sous un titre « Stock commun »
  class PartRowComponent < ViewComponent::Base
    def initialize(part:, note: nil, show_scope: true)
      @part, @note, @show_scope = part, note, show_scope
    end

    def self.pill_for(part)
      quantity = ApplicationController.helpers.part_quantity(part.quantity_on_hand, part.unit)
      if part.quantity_on_hand <= 0
        StatusPillComponent.new(status: :overdue, label: I18n.t("gb.part_row.out_of_stock", quantity: quantity))
      elsif part.below_threshold?
        StatusPillComponent.new(status: :due_soon, label: I18n.t("gb.part_row.below_threshold", quantity: quantity))
      else
        StatusPillComponent.new(status: :upcoming, label: quantity)
      end
    end

    def call
      link_to helpers.part_path(@part), class: "gb-task gb-part" do
        safe_join([
          tag.span(class: "gb-task__body") do
            safe_join([ tag.span(@part.name, class: "gb-task__title"), tag.span(meta, class: "gb-task__meta"),
              (tag.span(@note, class: "gb-task__meta gb-task__note") if @note) ].compact)
          end,
          render(self.class.pill_for(@part))
        ])
      end
    end

    private
      def meta
        [
          (helpers.part_scope(@part) if @show_scope),
          @part.location,
          @part.manufacturer,
          (t("gb.part_row.reference", reference: @part.reference) if @part.reference)
        ].compact.join(" · ")
      end
  end
end
