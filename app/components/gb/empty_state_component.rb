module Gb
  # État vide : ce qui manque, puis quoi faire (un exemple ou un bouton). Une
  # icône au trait, un titre facultatif, le texte en contenu.
  #
  #   render Gb::EmptyStateComponent.new(icon: :log, title: "Journal vide",
  #     action: [ "Enregistrer une intervention", new_boat_intervention_path(boat) ]).with_content("…")
  class EmptyStateComponent < ViewComponent::Base
    ICONS = {
      boat: '<path d="M12 3v12"/><path d="M12 4l6 9h-6"/><path d="M3 17h18l-2 4H5z"/>',
      calendar: '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18"/><path d="M8 3v4M16 3v4"/>',
      log: '<path d="M6 3h12v18H6z"/><path d="M9 8h6M9 12h6M9 16h4"/>',
      tree: '<rect x="9" y="3" width="6" height="5" rx="1"/><rect x="3" y="16" width="6" height="5" rx="1"/><rect x="15" y="16" width="6" height="5" rx="1"/><path d="M12 8v4M6 16v-4h12v4"/>',
      box: '<path d="M3 7l9-4 9 4v10l-9 4-9-4z"/><path d="M3 7l9 4 9-4M12 11v10"/>'
    }.freeze

    def initialize(icon:, title: nil, action: nil, primary: false)
      @icon = ICONS.fetch(icon.to_sym)
      @title, @action, @primary = title, action, primary
    end

    def call
      tag.div(class: "empty-state") do
        safe_join([
          tag.svg(@icon.html_safe, width: 28, height: 28, viewBox: "0 0 24 24", fill: "none", stroke: "currentColor",
            "stroke-width": 2, "stroke-linecap": "round", "stroke-linejoin": "round", aria: { hidden: true }),
          (tag.p(@title, class: "empty-state__title") if @title),
          tag.p(content, class: "empty-state__text"),
          (render(ButtonComponent.new(variant: @primary ? :primary : :secondary, href: @action.last).with_content(@action.first)) if @action)
        ].compact)
      end
    end
  end
end
