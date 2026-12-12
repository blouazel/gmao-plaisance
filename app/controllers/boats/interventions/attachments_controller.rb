# Removes one photo or invoice of an intervention.
class Boats::Interventions::AttachmentsController < ApplicationController
  include BoatScoped

  def destroy
    intervention = @boat.interventions.find(params[:intervention_id])
    attachment = intervention.photos.attachments.or(intervention.invoices.attachments).find(params[:id])
    attachment.purge_later
    redirect_to edit_boat_intervention_path(@boat, intervention), notice: t(".success", name: attachment.filename), status: :see_other
  end
end
