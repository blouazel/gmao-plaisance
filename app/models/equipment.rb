class Equipment < ApplicationRecord
  include AttachmentRules

  belongs_to :boat
  belongs_to :catalog_equipment_model, class_name: "Catalog::EquipmentModel", optional: true, inverse_of: :equipment
  belongs_to :catalog_product, class_name: "Catalog::Product", optional: true, inverse_of: :equipment
  belongs_to :parent, class_name: "Equipment", optional: true, inverse_of: :children
  has_many :children, -> { in_tree_order }, class_name: "Equipment", foreign_key: :parent_id,
    dependent: :destroy, inverse_of: :parent
  # Units it replaced, newest first. Before the readings: the old meter's go with them.
  has_many :replacements, -> { newest_first }, class_name: "EquipmentReplacement", dependent: :destroy, inverse_of: :equipment
  # The readings of its current meter: those of a meter replaced with an older unit are kept by the replacement.
  has_many :hour_meter_readings, -> { current.chronological.reverse_order }, dependent: :destroy
  has_many :maintenance_plans, -> { order(:title) }, dependent: :destroy, inverse_of: :equipment
  has_many :maintenance_tasks, dependent: :destroy
  has_many :interventions, -> { newest_first }, dependent: :destroy, inverse_of: :equipment
  # Spare parts kept for it: the parts stay in the stock when it goes.
  has_many :equipment_parts, dependent: :delete_all
  has_many :parts, through: :equipment_parts
  # Manuals, warranty, wiring diagrams…
  has_many_attached :documents

  attachment_rules :documents, content_types: DOCUMENTS, max_count: 20

  enum :side, { center: 0, port: 1, starboard: 2 }, validate: { allow_nil: true }

  # Top-level systems of a boat. Only a system (an item without parent) has
  # its own; everything under it takes the system's, also when moved.
  enum :category, {
    propulsion: 0, standing_rigging: 1, running_rigging: 2, deck_hardware: 13, sails: 3, hull_and_deck: 4,
    steering: 5, electrical: 6, electronics: 7, plumbing: 8, safety: 9, anchoring: 10, comfort: 11, tender: 12
  }, prefix: true, validate: { allow_nil: true }

  scope :roots, -> { where(parent_id: nil) }
  # Port engine before starboard when they share a name and a position.
  scope :in_tree_order, -> { order(:position, :name, :side) }

  normalizes :name, :brand, :model_ref, :serial_number, with: ->(value) { value.squish.presence }

  before_validation :inherit_category, if: :parent
  after_update :spread_category, if: :saved_change_to_category?

  validates :name, presence: true, length: { maximum: 100 }
  validate :parent_in_same_boat
  validate :parent_not_a_descendant

  # "Moteur" on the port side reads "Moteur bâbord".
  def display_name
    port? || starboard? ? "#{name} #{self.class.human_attribute_name("side.#{side}").downcase}" : name
  end

  # The kind of catalog products it can be: an engine has an hour meter,
  # comes from the engine of a boat template or is named so ("Moteur
  # tribord", "Hors-bord"), even when its hour meter was left unchecked; a
  # propeller comes from a template's propeller or is named "Hélice…".
  def catalog_kind
    if tracks_hours? || catalog_equipment_model&.key == "engine" || name.to_s.match?(/\A(moteur|hors-bord)\b/i)
      "engine"
    elsif catalog_equipment_model&.key == "propeller" || name.to_s.match?(/\Ahélice\b/i)
      "propeller"
    end
  end

  # Whether a manufacturer plan of the catalog can be copied onto it: one
  # of the products of its kind, when it is not linked to the catalog yet.
  def catalog_fittable?
    catalog_product_id.nil? && catalog_kind.present?
  end

  def make_and_model
    [ brand, model_ref ].compact.join(" ").presence
  end

  def latest_reading
    hour_meter_readings.first
  end

  def current_hours
    hour_meter_readings.pick(:hours)
  end

  USAGE_WINDOW = 365
  USAGE_MIN_SPAN = 30

  # Average hours run per day over the year before the latest reading, to
  # estimate when a deadline in hours will be reached. Nil when the readings
  # span less than a month or show no use. Works on the loaded readings.
  def hours_per_day
    readings = hour_meter_readings.to_a
    latest = readings.first or return
    oldest = readings.select { |reading| reading.read_on >= latest.read_on - USAGE_WINDOW }.last
    days = (latest.read_on - oldest.read_on).to_i
    used = latest.hours - oldest.hours
    used.fdiv(days) if days >= USAGE_MIN_SPAN && used.positive?
  end

  def ancestors
    node, list = parent, []
    while node
      list.unshift(node)
      node = node.parent
    end
    list
  end

  def depth = ancestors.size

  # This equipment and everything stored under it: the history of an engine
  # includes its water pump impeller.
  def subtree_ids
    [ id, *descendant_ids_in(Equipment.where(boat_id: boat_id).select(:id, :parent_id).to_a) ]
  end

  # Equipment of the same boat this one can be moved under: neither itself nor one of its descendants.
  def possible_parents
    candidates = Equipment.where(boat_id: boat_id).in_tree_order.to_a
    return candidates if new_record?

    excluded = descendant_ids_in(candidates) << id
    candidates.reject { |item| excluded.include?(item.id) }
  end

  def category_name
    self.class.human_attribute_name("category.#{category}") if category
  end

  private
    def inherit_category
      self.category = parent.category
    end

    def spread_category
      Equipment.where(id: subtree_ids - [ id ]).update_all(category: self.class.categories[category], updated_at: Time.current)
    end

    def parent_in_same_boat
      errors.add(:parent, :invalid) if parent && parent.boat_id != boat_id
    end

    def parent_not_a_descendant
      return if new_record? || parent.nil?

      errors.add(:parent, :descendant) if parent.id == id || parent.ancestors.any? { |node| node.id == id }
    end

    def descendant_ids_in(candidates)
      by_parent = candidates.group_by(&:parent_id)
      queue, ids = [ id ], []
      while (current = queue.shift)
        children_ids = Array(by_parent[current]).map(&:id)
        ids.concat(children_ids)
        queue.concat(children_ids)
      end
      ids
    end
end
