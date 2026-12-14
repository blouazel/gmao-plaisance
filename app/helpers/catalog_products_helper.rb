module CatalogProductsHelper
  # Products of the catalog for a select, grouped by brand: "Yanmar 3YM30 ·
  # 29 ch · in-bord". Without a kind, engines and propellers both, the kind
  # in the group's label ("Yanmar · moteurs").
  def catalog_product_options(kind: nil, selected: nil)
    products = Catalog::Product.ordered
    products = products.where(kind: kind) if kind
    groups = products.group_by { |product| kind ? product.brand : catalog_product_group(product) }.transform_values do |list|
      list.map { |product| [ catalog_product_label(product), product.id ] }
    end
    grouped_options_for_select(groups, selected)
  end

  # Makes and models of the catalog, for the suggestions of the equipment form.
  def catalog_products_for_suggestions
    Catalog::Product.ordered.left_joins(:maintenance_plans).group(:id).select("catalog_products.*, count(catalog_maintenance_plans.id) AS plans_count")
      .map { |product| { brand: product.brand, model: product.model_ref, name: product.name, plans: product.plans_count } }
  end

  def catalog_product_label(product)
    [ product.name, (t("catalog_products.power", value: product.power_hp) if product.power_hp),
      (t("catalog_products.propulsion.#{product.propulsion}") if product.propulsion) ].compact.join(" · ")
  end

  private
    def catalog_product_group(product)
      "#{product.brand} · #{t("catalog_products.kinds.#{product.kind}")}"
    end
end
