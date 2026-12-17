# The spare parts of an equipment, as its page lists them: the parts kept
# for it, and the parts its maintenance plans use, each once, by name.
#
#   Equipment::SpareParts.new(engine).each do |entry|
#     entry.part   # => #<Part "Filtre à gasoil">
#     entry.link   # => the EquipmentPart to detach, nil when only a plan uses it
#     entry.plans  # => ["Vidange huile moteur"]
#   end
class Equipment::SpareParts
  include Enumerable

  Entry = Data.define(:part, :link, :plans)

  def initialize(equipment)
    @equipment = equipment
  end

  def each(&) = entries.each(&)

  # Parts of the stock that can still be attached: common stock and the boat's own.
  def attachable_parts
    linked_ids = @equipment.equipment_parts.pluck(:part_id)
    @equipment.boat.user.parts.usable_on(@equipment.boat).where.not(id: linked_ids).includes(:boat)
  end

  private
    def entries
      @entries ||= begin
        links = @equipment.equipment_parts.includes(:part).index_by(&:part_id)
        plan_parts = PlanPart.joins(:maintenance_plan).where(maintenance_plans: { equipment_id: @equipment.id })
          .includes(:part, :maintenance_plan).group_by(&:part_id)
        parts = (links.values.map(&:part) + plan_parts.values.map { |list| list.first.part }).uniq
        parts.sort_by { |part| [ part.name.downcase, part.id ] }.map do |part|
          Entry.new(part:, link: links[part.id], plans: Array(plan_parts[part.id]).map { |plan_part| plan_part.maintenance_plan.title }.sort)
        end
      end
    end
end
