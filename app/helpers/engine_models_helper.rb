module EngineModelsHelper
  # Engines of the catalog grouped by brand, for a select: "Yanmar 3YM30 · 29 ch".
  def engine_model_options(selected = nil)
    groups = Catalog::EngineModel.ordered.group_by(&:brand).transform_values do |models|
      models.map { |model| [ engine_model_label(model), model.id ] }
    end
    grouped_options_for_select(groups, selected)
  end

  def engine_model_label(model)
    [ model.name, (t("engine_models.power", value: model.power_hp) if model.power_hp),
      t("engine_models.propulsion.#{model.propulsion}") ].compact.join(" · ")
  end
end
