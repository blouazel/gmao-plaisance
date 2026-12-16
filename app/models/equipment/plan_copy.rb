# Copies plans of the catalog (a manufacturer's plans, or the ones of a
# template item) onto an equipment, with their parts. The copies are the
# owner's own: they keep only a catalog_maintenance_plan_id to trace their
# origin, and can be changed freely afterwards.
#
# Parts go to the common stock, unless one usable on the boat already has
# the same reference or the same name: two engines of the same family then
# share their filters. A plan already copied from the same catalog plan is
# not copied twice.
#
# Without an hour meter, the plans keep only their calendar or season
# ("100 h or each season" becomes "each season"); a plan in hours alone is
# left out. The owner turns the hour meter on to get the hours too.
#
# The plans count from the equipment's installation, or from today and its
# current hours when it already has readings: nothing is known of the
# services done before. A replacement gives its own date and hours instead.
#
#   Equipment::PlanCopy.new(equipment).copy(product.maintenance_plans)
#   Equipment::PlanCopy.new(equipment, last_done_on: replaced_on, last_done_hours: 0).copy(...)
class Equipment::PlanCopy
  attr_reader :equipment

  def initialize(equipment, last_done_on: nil, last_done_hours: nil)
    @equipment = equipment
    @baseline = { last_done_on: last_done_on, last_done_hours: last_done_hours } if last_done_on
  end

  def copy(templates)
    copied = equipment.maintenance_plans.where.not(catalog_maintenance_plan_id: nil).pluck(:catalog_maintenance_plan_id)
    templates.each do |template|
      copy_plan(template) unless copied.include?(template.id) || !copiable?(template)
    end
  end

  private
    def boat = equipment.boat

    def copy_plan(template)
      plan = equipment.maintenance_plans.create!(
        catalog_maintenance_plan: template, title: template.title, instructions: template.instructions,
        interval_months: template.interval_months, interval_hours: (template.interval_hours if equipment.tracks_hours?),
        season: template.season,
        **baseline
      )
      template.plan_parts.each do |item|
        plan.plan_parts.create!(catalog_plan_part: item, part: part_for(item), quantity: item.quantity)
      end
    end

    def copiable?(template)
      equipment.tracks_hours? || template.interval_months || template.season
    end

    def baseline
      @baseline ||=
        if (hours = equipment.current_hours)
          { last_done_on: boat.user.today, last_done_hours: hours }
        else
          {}
        end
    end

    def part_for(item)
      parts = boat.user.parts.usable_on(boat).order(:boat_id)
      (item.reference && parts.find_by(reference: item.reference)) ||
        parts.find_by("lower(parts.name) = ?", item.name.downcase) ||
        boat.user.parts.create!(name: item.name, reference: item.reference, unit: item.unit)
    end
end
