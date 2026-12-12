require "test_helper"

# Photos, invoices and manuals are only served to a signed-in user.
class ActiveStorageAccessTest < ActionDispatch::IntegrationTest
  setup do
    @intervention = interventions(:impeller_replacement)
    @intervention.invoices.attach(fixture_file_upload("invoice.pdf", "application/pdf"))
    @invoice = @intervention.invoices.first
  end

  test "signed out, a file URL leads to the sign-in page" do
    get rails_blob_path(@invoice)

    assert_redirected_to new_session_path
  end

  test "signed in, the file is served" do
    sign_in_as users(:one)
    get rails_blob_path(@invoice)

    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_equal "application/pdf", response.media_type
  end
end
