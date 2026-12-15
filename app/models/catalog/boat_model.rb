# A boat template ("Voilier", "Bateau à moteur"): the usual equipment tree of
# that kind of boat, offered when a boat is created.
class Catalog::BoatModel < ApplicationRecord
  has_many :equipment_models, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :boat_model
  has_many :boats, foreign_key: :catalog_boat_model_id, dependent: :nullify, inverse_of: :catalog_boat_model

  enum :kind, Boat.kinds, validate: true

  validates :slug, presence: true, uniqueness: true
  validates :name, presence: true

  scope :ordered, -> { order(:position, :id) }

  def self.for_kind(kind) = ordered.find_by(kind: kind)

  # Creates or updates the template described in +path+. Replayable: items are
  # matched on their key, and items no longer listed are removed (equipment
  # already copied from them stays, without its catalog link). Items may carry
  # calendar plans (see Catalog::EquipmentModel#load_plans).
  def self.load_file(path)
    data = YAML.safe_load_file(path).deep_symbolize_keys
    transaction do
      model = find_or_initialize_by(slug: data.fetch(:slug))
      model.update!(data.slice(:name, :kind, :position))
      kept = model.load_equipment(data.fetch(:equipment), parent: nil)
      model.equipment_models.where.not(id: kept).delete_all
      model
    end
  end

  # Ids of the items checked when the form opens: preselected, under a
  # preselected parent.
  def preselected_ids
    @preselected_ids ||= collect_preselected_ids
  end

  def reload(...)
    @preselected_ids = nil
    super
  end

  def load_equipment(items, parent:)
    items.each_with_index.flat_map do |item, index|
      record = equipment_models.find_or_initialize_by(key: item.fetch(:key))
      record.update!(
        parent: parent, position: index, name: item.fetch(:name), category: item[:category],
        tracks_hours: item.fetch(:tracks_hours, false), per_engine: item.fetch(:per_engine, false),
        preselected: item.fetch(:preselected, true)
      )
      record.load_plans(item.fetch(:plans, []))
      [ record.id, *load_equipment(item.fetch(:children, []), parent: record) ]
    end
  end

  private
    def collect_preselected_ids
      by_parent = equipment_models.group_by(&:parent_id)
      walk = ->(parent_id) do
        by_parent.fetch(parent_id, []).select(&:preselected?).flat_map { |item| [ item.id, *walk.(item.id) ] }
      end
      walk.(nil)
    end
end
