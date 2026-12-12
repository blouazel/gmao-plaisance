require "test_helper"

class Boats::Equipment::DocumentsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @boat, @engine = boats(:alize), equipment(:port_engine)
    @engine.documents.attach(fixture_file_upload("invoice.pdf", "application/pdf"))
  end

  test "removes a document" do
    delete boat_equipment_document_path(@boat, @engine, @engine.documents.first)

    assert_redirected_to edit_boat_equipment_path(@boat, @engine)
    assert_not @engine.reload.documents.attached?
  end

  test "documents of another equipment are out of reach" do
    delete boat_equipment_document_path(@boat, equipment(:starboard_engine), @engine.documents.first)

    assert_response :not_found
    assert @engine.reload.documents.attached?
  end
end
