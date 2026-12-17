require "csv"

# A simple CSV export of the account, one file per kind of data: the
# maintenance log, the open tasks, the equipment of each boat and the spare
# parts stock.
#
# Written for a spreadsheet set to French: semicolons between columns,
# decimal commas, a UTF-8 byte order mark so accents survive in Excel.
# Amounts are in euros, dates in ISO format (2026-03-14).
class User::Export
  KINDS = %w[ interventions tasks equipment parts ].freeze

  # A cell starting with one of these would be read as a formula by a spreadsheet.
  FORMULA_START = /\A[=+\-@\t\r]/
  NUMBER = /\A-?\d+(,\d+)?\z/

  attr_reader :user, :kind

  def initialize(user, kind)
    raise ArgumentError, "unknown export: #{kind}" unless KINDS.include?(kind.to_s)

    @user, @kind = user, kind.to_s
  end

  def filename
    "gmao-plaisance-#{I18n.t("exports.#{kind}.filename")}-#{user.today.iso8601}.csv"
  end

  def to_csv
    "﻿" + CSV.generate(col_sep: ";") do |csv|
      csv << I18n.t("exports.#{kind}.headers").map { |header| cell(header) }
      rows.each { |row| csv << row.map { |value| cell(value) } }
    end
  end

  private
    def rows
      send(kind)
    end

    def interventions
      Intervention.where(boat: user.boats)
        .includes(:boat, :equipment, :maintenance_task, stock_movements: :part)
        .order(performed_on: :desc, id: :desc)
        .map do |intervention|
          [
            intervention.performed_on,
            intervention.boat.name,
            intervention.equipment.display_name,
            intervention.title,
            intervention.hours,
            Intervention.human_attribute_name("performed_by.#{intervention.performed_by}"),
            intervention.provider_name,
            euros(intervention.billed_labor_cents),
            euros(intervention.equipment_price_cents),
            euros(intervention.parts_cost_cents),
            intervention.stock_movements.map { |movement| "#{movement.part.name} × #{decimal(movement.used_quantity)}" }.join(", ").presence,
            intervention.notes
          ]
        end
    end

    def tasks
      open_tasks = user.maintenance_tasks.for_schedule.includes(:boat)
      MaintenanceTask.by_urgency(open_tasks, today: user.today).map do |task|
        [
          task.boat.name,
          task.equipment.display_name,
          task.title,
          I18n.t("exports.tasks.kinds.#{task.kind}"),
          task.priority_name,
          I18n.t("exports.tasks.statuses.#{task.due_status(today: user.today)}"),
          task.due_on,
          task.due_hours,
          task.equipment.tracks_hours? ? task.current_hours : nil,
          task.description
        ]
      end
    end

    # Boat by boat, each piece of equipment after its parent.
    def equipment
      user.boats.includes(equipment: :hour_meter_readings).flat_map do |boat|
        children = boat.equipment.group_by(&:parent_id)
        walk = ->(parent) { children.fetch(parent&.id, []).flat_map { |item| [ [ item, parent ], *walk.(item) ] } }
        walk.(nil).map do |item, parent|
          [
            boat.name,
            parent&.display_name,
            item.display_name,
            item.category_name,
            item.brand,
            item.model_ref,
            item.serial_number,
            item.installed_on,
            item.warranty_until,
            (item.current_hours if item.tracks_hours?)
          ]
        end
      end
    end

    def parts
      user.parts.includes(:boat).map do |part|
        [
          part.name,
          part.manufacturer,
          part.reference,
          part.boat&.name || I18n.t("exports.parts.shared_stock"),
          part.location,
          decimal(part.quantity_on_hand),
          Part.human_attribute_name("unit.#{part.unit}"),
          decimal(part.reorder_threshold),
          euros(part.unit_price_cents)
        ]
      end
    end

    def euros(cents)
      decimal(cents.to_d / 100, precision: 2) if cents
    end

    def decimal(value, precision: nil)
      return if value.nil?

      value = value.to_d
      value = value.to_i if precision.nil? && value.frac.zero?
      ActiveSupport::NumberHelper.number_to_rounded(value, precision: precision || 2, strip_insignificant_zeros: precision.nil?,
        separator: ",", delimiter: "")
    end

    def cell(value)
      value = value.iso8601 if value.respond_to?(:iso8601)
      formula = value.is_a?(String) && value.match?(FORMULA_START) && !value.match?(NUMBER)
      formula ? "'#{value}" : value
    end
end
