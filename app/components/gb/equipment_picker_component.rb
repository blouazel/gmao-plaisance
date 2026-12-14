module Gb
  # Choix d'un équipement de l'arbre d'un bateau par listes en cascade : la
  # première liste ne montre que les équipements de premier niveau ; chaque
  # choix qui a des sous-équipements ouvre une liste « Sous-équipement ». Le
  # dernier niveau choisi est retenu, même s'il a des enfants : laisser la
  # liste suivante sur « Aucun en particulier » garde le niveau au-dessus.
  #
  # La valeur envoyée est un champ caché (equipment_id) que le contrôleur
  # Stimulus equipment-picker tient à jour. Les listes sont rendues côté
  # serveur jusqu'à l'équipement déjà choisi (modification, formulaire
  # renvoyé avec des erreurs).
  #
  #   render Gb::EquipmentPickerComponent.new(form: form, equipment: boat.equipment)
  class EquipmentPickerComponent < ViewComponent::Base
    def initialize(form:, equipment:, attribute: :equipment_id, required: true)
      @form, @attribute, @required = form, attribute, required
      @by_parent = equipment.group_by(&:parent_id)
      @by_id = equipment.index_by(&:id)
    end

    def call
      tag.div(class: "gb-cascade", data: { controller: "equipment-picker", equipment_picker_tree_value: tree.to_json }) do
        safe_join([
          @form.hidden_field(@attribute, id: nil, data: { equipment_picker_target: "value" }),
          *levels.each_with_index.map { |(parent_id, chosen), index| level(index, parent_id, chosen) },
          tag.template(level(nil, nil, nil), data: { equipment_picker_target: "template" })
        ])
      end
    end

    private
      # [parent_id, chosen id] for each list shown: the chain from the top
      # level down to the chosen item, then its children if it has any.
      def levels
        chain = path.each_with_index.map { |item, index| [ index.zero? ? nil : path[index - 1].id, item.id ] }
        chain << [ path.last&.id, nil ] if chain.empty? || @by_parent[path.last.id]
        chain
      end

      def path
        @path ||= begin
          item = @by_id[@form.object.public_send(@attribute)]
          item ? [ *ancestors(item), item ] : []
        end
      end

      def ancestors(item)
        parent = @by_id[item.parent_id]
        parent ? [ *ancestors(parent), parent ] : []
      end

      # Without an index, the template the controller copies for a new level.
      def level(index, parent_id, chosen)
        top = index&.zero?
        id = top ? base_id : "#{base_id}_#{index || "level"}"
        tag.div(class: "field", data: { equipment_picker_target: ("level" if index) }) do
          safe_join([
            label_tag(id, top ? @form.object.class.human_attribute_name(@attribute) : t("gb.equipment_picker.sub_equipment")),
            select_tag(nil, options(parent_id, chosen, top, listed: !index.nil?), id: id, required: top && @required,
              data: { action: "equipment-picker#choose" })
          ])
        end
      end

      # The template lists no item: the controller adds the children of the choice.
      def options(parent_id, chosen, top, listed:)
        blank = content_tag(:option, top ? "" : t("gb.equipment_picker.none"), value: "")
        items = listed ? Array(@by_parent[parent_id]).map { |item| [ item.display_name, item.id ] } : []
        safe_join([ blank, options_for_select(items, chosen) ])
      end

      # Children of each item, by parent id ("" for the top level).
      def tree
        @by_parent.to_h { |parent_id, items| [ parent_id.to_s, items.map { |item| [ item.id, item.display_name ] } ] }
      end

      def base_id
        "#{@form.object_name}_#{@attribute}"
      end
  end
end
