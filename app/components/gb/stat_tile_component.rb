module Gb
  # Tuile de synthèse de l'échéancier (gb-stat) : un nombre et un libellé.
  # Trois côte à côte : en retard (danger), sous 30 jours (warning), à venir (neutral).
  #
  #   render Gb::StatTileComponent.new(count: 2, label: "En retard", tone: :danger, href: "#overdue")
  class StatTileComponent < ViewComponent::Base
    TONES = %i[danger warning neutral].freeze

    def initialize(count:, label:, tone:, href: nil)
      @tone = tone.to_sym
      raise ArgumentError, "unknown tone: #{tone}" unless TONES.include?(@tone)

      @count, @label, @href = count, label, href
    end

    def call
      body = safe_join([ tag.span(@count, class: "gb-stat__n"), tag.span(@label, class: "gb-stat__l") ])
      classes = "gb-stat gb-stat--#{@tone}"
      @href ? link_to(body, @href, class: classes) : tag.div(body, class: classes)
    end
  end
end
