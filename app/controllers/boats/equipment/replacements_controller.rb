# Replaces the unit fitted as an equipment by another one (see Equipment::Replacement).
class Boats::Equipment::ReplacementsController < ApplicationController
  include BoatScoped
  include EquipmentScoped
  include AttachmentParams

  def new
    @replacement = Equipment::Replacement.new(@equipment)
  end

  def create
    @replacement = Equipment::Replacement.new(@equipment, replacement_params)

    if @replacement.save
      redirect_to boat_equipment_path(@boat, @equipment), notice: success_message
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def replacement_params
      attributes = params.expect(replacement: [ :replaced_on, :brand, :model_ref, :serial_number, :warranty_until, :hours,
        :apply_catalog_plan, :performed_by, :provider_name, :labor_cost, :equipment_price, :notes, kept_plan_ids: [], photos: [], invoices: [] ])
      keep_attachments(Intervention.new, attributes, many: %i[ photos invoices ]).to_h
    end

    def success_message
      message = t(".success", name: @equipment.display_name, date: l(@replacement.replaced_on, format: :long))
      parts = @replacement.orphaned_parts
      parts.any? ? "#{message} #{t(".orphaned_parts", count: parts.size, names: parts.map(&:name).to_sentence)}" : message
    end
end
