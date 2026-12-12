# Removes one document (manual, warranty…) of a piece of equipment.
class Boats::Equipment::DocumentsController < ApplicationController
  include BoatScoped
  include EquipmentScoped

  def destroy
    document = @equipment.documents.attachments.find(params[:id])
    document.purge_later
    redirect_to edit_boat_equipment_path(@boat, @equipment), notice: t(".success", name: document.filename), status: :see_other
  end
end
