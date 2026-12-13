# A common marine engine ("Yanmar 3YM30", "Volvo Penta D2-40") and the
# maintenance plans of its manufacturer's manual. Picking one for an engine
# copies its plans and their parts (see Equipment::EngineFitting).
class Catalog::EngineModel < ApplicationRecord
  has_many :maintenance_plans, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :engine_model
  has_many :equipment, foreign_key: :catalog_engine_model_id, dependent: :nullify, inverse_of: :catalog_engine_model

  enum :propulsion, { inboard: 0, outboard: 1 }, validate: true

  validates :slug, presence: true, uniqueness: true
  validates :brand, :model_ref, :source, presence: true
  validates :power_hp, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validates :oil_capacity_liters, numericality: { greater_than: 0 }, allow_nil: true

  scope :ordered, -> { order(:position, :id) }

  def name = "#{brand} #{model_ref}"

  # Creates or updates the engines described in +path+. Replayable: engines
  # are matched on their slug, plans on their key and parts on their name;
  # what is no longer listed is removed (copies already made stay, without
  # their catalog link).
  #
  # A plan or part may vary with the engine: in names, "%{model}" becomes
  # the engine's name ("Turbine Yanmar 3YM30"); a quantity given as a name
  # ("oil_capacity_liters", "spark_plugs") is read from the engine's
  # quantities, and the part is left out when the engine does not give it.
  def self.load_file(path)
    data = YAML.safe_load_file(path, aliases: true).deep_symbolize_keys
    transaction do
      data.fetch(:engines).map.with_index do |attributes, index|
        model = find_or_initialize_by(slug: attributes.fetch(:slug))
        model.update!(attributes.slice(:brand, :model_ref, :propulsion, :power_hp, :oil_capacity_liters, :source)
          .merge(position: data.fetch(:position, 0) * 100 + index))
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
