require "test_helper"

class InterventionsControllerTest < ActionDispatch::IntegrationTest
  test "with several boats, asks which one" do
    sign_in_as users(:one)
    get new_intervention_path

    assert_response :success
    assert_select ".boat-card[href='#{new_boat_intervention_path(boats(:alize))}']", /Alizé/
    assert_select ".boat-card", 2
  end

  test "with one boat, goes straight to its form" do
    sign_in_as users(:two)
    get new_intervention_path

    assert_redirected_to new_boat_intervention_path(boats(:other_users_boat))
  end

  test "without a boat, asks for one" do
    sign_in_as users(:two)
    boats(:other_users_boat).destroy!
    get new_intervention_path

    assert_redirected_to new_boat_path
  end
end
