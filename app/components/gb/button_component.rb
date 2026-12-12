module Gb
  # Bouton du design system (classes gb-btn). Rend un <a> si href est donné,
  # sinon un <button>. Le libellé est le contenu du bloc.
  #
  #   render Gb::ButtonComponent.new(type: :submit).with_content("Enregistrer")
  #   render(Gb::ButtonComponent.new(variant: :secondary, href: boats_path)) { "Annuler" }
  class ButtonComponent < ViewComponent::Base
    VARIANTS = %i[primary secondary fab].freeze

    def initialize(variant: :primary, href: nil, type: :button, icon_only: false, **html_options)
      @variant = variant.to_sym
      raise ArgumentError, "unknown variant: #{variant}" unless VARIANTS.include?(@variant)

      @href, @type, @icon_only, @html_options = href, type, icon_only, html_options
    end

    def call
      if @href
        link_to content, @href, **@html_options.except(:class), class: css_classes
      else
        tag.button content, type: @type, **@html_options.except(:class), class: css_classes
      end
    end

    private
      def css_classes
        classes = [ "gb-btn", "gb-btn--#{@variant}" ]
        classes << "gb-btn--primary" if @variant == :fab
        classes << "gb-btn--icon" if @icon_only
        class_names(classes, @html_options[:class])
      end
  end
end
