require "test_helper"

class Account::ExportsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    travel_to Date.new(2026, 12, 12)
  end

  test "show downloads a CSV file" do
    get account_export_path("parts", format: :csv)

    assert_response :success
    assert_equal "text/csv; charset=utf-8", response.media_type + "; charset=" + response.charset.downcase
    assert_match(/attachment; filename="gmao-plaisance-stock-2026-12-12.csv"/, response.headers["Content-Disposition"])
    assert_includes response.body, "Huile 15W40"
  end

  test "every kind can be downloaded" do
    User::Export::KINDS.each do |kind|
      get account_export_path(kind, format: :csv)
      assert_response :success
    end
  end

  test "an unknown kind does not exist" do
    get "/account/exports/users.csv"
    assert_response :not_found
  end

  test "requires a signed-in user" do
    sign_out
    get account_export_path("parts", format: :csv)
    assert_redirected_to new_session_path
  end
end
