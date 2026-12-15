# Creates a boat and, when a template is chosen, copies the items checked in
# its equipment tree, in a single transaction. The copies are the owner's
# own: they keep only a catalog_equipment_model_id to trace their origin.
#
# An item is copied only when its parent is copied too. With two engines,
# the per-engine items (engine, gearbox, shaft line, propeller) are copied
# twice, port and starboard, with everything under them.
#
# Each item copied gets the plans of its template item (the life raft's
# service every three years), and when an engine of the catalog is chosen,
# each engine copied gets its manufacturer plans (see Equipment::PlanCopy).
#
#   outfitting = Boat::Outfitting.new(boat, boat_model_id: 1, equipment_model_ids: [ 3, 4 ], engine_count: 2)
#   outfitting.save # => true
class Boat::Outfitting
  include ActiveModel::Model
  include ActiveModel::Attributes

  ENGINE_COUNTS = [ 1, 2 ].freeze
  # The template item that receives the engine of the catalog.
  ENGINE_KEY = "engine"

  attribute :boat_model_id, :integer
  attribute :equipment_model_ids
  attribute :engine_count, :integer, default: 1
  attribute :engine_model_id, :integer

  attr_reader :boat

  delegate :errors, to: :boat

  # Without a choice, the template matching the boat's kind with its usual items.
  def self.default_for(boat)
    new(boat, boat_model_id: Catalog::BoatModel.for_kind(boat.kind)&.id)
  end

  def initialize(boat, attributes = {})
    @boat = boat
    super(attributes)
    self.engine_count = 1 unless ENGINE_COUNTS.include?(engine_count)
  end

  def engine_model
    @engine_model ||= Catalog::Product.engine.find_by(id: engine_model_id) if engine_model_id
  end

  def boat_model
    @boat_model ||= Catalog::BoatModel.find_by(id: boat_model_id) if boat_model_id
  end

  # Items checked in the chosen template; its usual items when none were sent.
  def selected_ids
    @selected_ids ||=
      if equipment_model_ids.nil?
        boat_model&.preselected_ids.to_a.to_set
      else
        Array(equipment_model_ids).compact_blank.map(&:to_i).to_set
      end
  end

  # Whether the form shows +equipment_model+ checked. The other templates
  # show their usual items, ready if the owner switches to one of them.
  def selected?(equipment_model)
    if equipment_model.boat_model_id == boat_model_id
      selected_ids.include?(equipment_model.id)
    else
      equipment_model.boat_model.preselected_ids.include?(equipment_model.id)
    end
  end

  def save
    return false if boat.invalid?

    ApplicationRecord.transaction do
      boat.catalog_boat_model = boat_model
      boat.save!
      copy_children_of(nil, under: nil) if boat_model
    end
    true
  end

  private
    def by_parent
      @by_parent ||= boat_model.equipment_models.includes(maintenance_plans: :plan_parts).to_a.group_by(&:parent_id)
    end

    def copy_children_of(parent_model_id, under:)
      by_parent.fetch(parent_model_id, []).each do |item|
        copy(item, under: under) if selected?(item)
      end
    end

    def copy(item, under:)
      sides_for(item, under).each do |side|
        equipment = boat.equipment.new(
          catalog_equipment_model: item, parent: under, name: item.name, category: item.category,
          tracks_hours: item.tracks_hours, side: side, position: item.position
        )
        Equipment::CatalogFitting.new(equipment, product_id: (engine_model&.id if item.key == ENGINE_KEY)).save!
        Equipment::PlanCopy.new(equipment).copy(item.maintenance_plans)
        copy_children_of(item.id, under: equipment)
      end
    end

    # Under an engine already copied per side, items are copied once.
    def sides_for(item, under)
      item.per_engine? && engine_count == 2 && under&.side.nil? ? %w[port starboard] : [ nil ]
    end
end
