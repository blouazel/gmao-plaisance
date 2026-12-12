require "test_helper"

class Boats::Interventions::AttachmentsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @boat, @intervention = boats(:alize), interventions(:impeller_replacement)
    @intervention.photos.attach(fixture_file_upload("photo.jpg", "image/jpeg"))
    @intervention.invoices.attach(fixture_file_upload("invoice.pdf", "application/pdf"))
  end

  test "removes one file" do
    invoice = @intervention.invoices.attachments.first

    delete boat_intervention_attachment_path(@boat, @intervention, invoice)

    assert_redirected_to edit_boat_intervention_path(@boat, @intervention)
    assert_equal "Fichier retiré : invoice.pdf.", flash[:notice]
    assert_not @intervention.reload.invoices.attached?
    assert @intervention.photos.attached?
  end

  test "files of another record are out of reach" do
    other = boats(:alize)
    other.photo.attach(fixture_file_upload("photo.jpg", "image/jpeg"))

    delete boat_intervention_attachment_path(@boat, @intervention, other.photo.attachment)

    assert_response :not_found
    assert other.reload.photo.attached?
  end
end
