# The "à commander" list: parts at or below their reorder threshold, and parts
# the tasks that are overdue or due soon will use and the stock does not cover.
#
#   list = Part::ShoppingList.new(Current.user)
#   list.entries # => [#<Part::ShoppingList::Entry part:, required:, tasks:>, …]
class Part::ShoppingList
  include Enumerable

  # +required+: what the urgent tasks will use, +tasks+: those tasks.
  Entry = Data.define(:part, :required, :tasks) do
    def shortfall = [ required - part.quantity_on_hand, 0 ].max

    def below_threshold? = part.below_threshold?
  end

  attr_reader :entries

  def initialize(user, boat: nil)
    tasks = boat ? boat.maintenance_tasks : user.maintenance_tasks
    schedule = MaintenanceTask::Schedule.new(tasks, today: user.today)
    urgent = (schedule.overdue + schedule.due_soon).select(&:maintenance_plan)
    parts = boat ? user.parts.usable_on(boat) : user.parts

    @entries = build_entries(parts.includes(:boat).to_a, urgent)
  end

  def each(&) = entries.each(&)

  def size = entries.size

  def entry_for(part) = entries.find { |entry| entry.part.id == part.id }

  private
    def build_entries(parts, urgent_tasks)
      tasks_by_plan = urgent_tasks.group_by(&:maintenance_plan_id)
      needs = Hash.new { |hash, part_id| hash[part_id] = { required: 0, tasks: [] } }
      PlanPart.where(maintenance_plan_id: tasks_by_plan.keys).find_each do |plan_part|
        tasks = tasks_by_plan.fetch(plan_part.maintenance_plan_id)
        needs[plan_part.part_id][:required] += plan_part.quantity * tasks.size
        needs[plan_part.part_id][:tasks].concat(tasks)
      end

      parts.filter_map do |part|
        need = needs.fetch(part.id, { required: 0, tasks: [] })
        entry = Entry.new(part: part, required: need[:required], tasks: need[:tasks])
        entry if entry.below_threshold? || entry.shortfall.positive?
      end
    end
end
