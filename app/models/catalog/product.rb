# A common product fitted on boats, an engine ("Yanmar 3YM30") or a
# propeller ("Max-Prop Easy"), with the maintenance plans of its
# manufacturer's manual. Picking one for an equipment copies its plans and
# their parts (see Equipment::CatalogFitting).
class Catalog::Product < ApplicationRecord
  has_many :maintenance_plans, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :product
  has_many :equipment, foreign_key: :catalog_product_id, dependent: :nullify, inverse_of: :catalog_product

  enum :kind, { engine: 0, propeller: 1 }, validate: true
  enum :propulsion, { inboard: 0, outboard: 1 }, validate: { allow_nil: true }

  validates :slug, presence: true, uniqueness: true
  validates :brand, :model_ref, :source, presence: true
  validates :power_hp, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validates :oil_capacity_liters, numericality: { greater_than: 0 }, allow_nil: true
  validates :propulsion, presence: true, if: :engine?

  scope :ordered, -> { order(:position, :id) }

  # The product of this make and model, whatever the case and the spaces:
  # what the owner typed in the equipment form.
  def self.matching(brand, model_ref)
    return if brand.blank? || model_ref.blank?

    find_by("lower(brand) = ? AND lower(model_ref) = ?", brand.squish.downcase, model_ref.squish.downcase)
  end

  def name = "#{brand} #{model_ref}"

  # Creates or updates the products described in +path+, of the file's kind
  # unless one says otherwise. Replayable: products are matched on their slug, plans on their key and parts on their name;
  # what is no longer listed is removed (copies already made stay, without
  # their catalog link).
  #
  # A plan or part may vary with the product: in names, "%{model}" becomes
  # its name ("Turbine Yanmar 3YM30"); a quantity given as a name
  # ("oil_capacity_liters", "spark_plugs") is read from the product's
  # quantities, and the part is left out when the product does not give it.
  def self.load_file(path)
    data = YAML.safe_load_file(path, aliases: true).deep_symbolize_keys
    transaction do
      data.fetch(:products).map.with_index do |attributes, index|
        model = find_or_initialize_by(slug: attributes.fetch(:slug))
        model.update!(attributes.slice(:brand, :model_ref, :propulsion, :power_hp, :oil_capacity_liters, :source)
          .merge(kind: attributes.fetch(:kind, data.fetch(:kind, "engine")), position: data.fetch(:position, 0) * 100 + index))
        quantities = attributes.fetch(:quantities, {}).merge(attributes.slice(:oil_capacity_liters))
        model.load_plans(attributes.fetch(:plans), quantities: quantities)
        model
      end
    end
  end

  def load_plans(items, quantities: {})
    kept = items.each_with_index.map do |item, index|
      plan = maintenance_plans.find_or_initialize_by(key: item.fetch(:key))
      plan.update!(
        position: index, title: item.fetch(:title).gsub("%{model}", name), instructions: item[:instructions],
        interval_months: item[:interval_months], interval_hours: item[:interval_hours], season: item[:season]
      )
      plan.load_parts(item.fetch(:parts, []), quantities: quantities)
      plan.id
    end
    maintenance_plans.where.not(id: kept).destroy_all
  end
end
