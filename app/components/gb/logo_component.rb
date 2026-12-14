module Gb
  # Logo de l'application (gb-logo) : une ancre dont la barre est une clé mixte,
  # sur une pastille marine. Décoratif par défaut : le nom de l'app l'accompagne.
  # Mêmes tracés que public/icon.svg et design/assets/logo.svg.
  #
  #   render Gb::LogoComponent.new(size: 32)
  class LogoComponent < ViewComponent::Base
    def initialize(size: 32, label: nil)
      @size, @label = size, label
    end

    def call
      tag.svg(**svg_attributes) do
        safe_join([ (tag.title(@label) if @label), defs, tile, wrench, anchor ].compact)
      end
    end

    private

    def svg_attributes
      accessibility = @label ? { role: "img" } : { aria: { hidden: true } }
      { xmlns: "http://www.w3.org/2000/svg", viewBox: "0 0 64 64", width: @size, height: @size, class: "gb-logo", focusable: "false" }
        .merge(accessibility)
    end

    def defs
      tag.defs do
        tag.mask(id: mask_id) do
          safe_join([
            tag.rect(width: 64, height: 64, fill: "#fff"),
            tag.path(d: "M58 22.5H49A2.5 2.5 0 0 0 49 27.5H58Z"),
            tag.path(d: "M18 25L16.5 22.4H13.5L12 25L13.5 27.6H16.5Z", stroke: "#000", "stroke-linejoin": "round")
          ])
        end
      end
    end

    def tile
      tag.rect(width: 64, height: 64, rx: 14, class: "gb-logo__tile")
    end

    def wrench
      tag.g(class: "gb-logo__fill", mask: "url(##{mask_id})") do
        safe_join([
          tag.circle(cx: 15, cy: 25, r: 6.5),
          tag.circle(cx: 49, cy: 25, r: 6.5),
          tag.rect(x: 15, y: 22.5, width: 34, height: 5)
        ])
      end
    end

    def anchor
      tag.g(class: "gb-logo__stroke", fill: "none", "stroke-linecap": "round", "stroke-linejoin": "round", "stroke-width": 5) do
        safe_join([
          tag.circle(cx: 32, cy: 12, r: 4.5, "stroke-width": 4),
          tag.path(d: "M32 17V53"),
          tag.path(d: "M14 40Q16 53 32 53Q48 53 50 40"),
          tag.path(d: "M10 43L14 36L18.5 41.5M54 43L50 36L45.5 41.5", "stroke-width": 4.5)
        ])
      end
    end

    def mask_id
      @mask_id ||= "gb-logo-cuts-#{object_id}"
    end
  end
end
