require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "new" do
    get new_registration_path
    assert_response :success
  end

  test "create signs the new user in" do
    assert_difference "User.count", 1 do
      post registration_path, params: { user: { email_address: "Nouveau@Example.com", password: "motdepasse", password_confirmation: "motdepasse" } }
    end

    assert_redirected_to root_path
    assert cookies[:session_id]
    assert_equal "nouveau@example.com", User.last.email_address
  end

  test "create ignores preferences in params" do
    post registration_path, params: { user: { email_address: "x@example.com", password: "motdepasse", password_confirmation: "motdepasse", hours_threshold_pct: 50 } }
    assert_equal 10, User.find_by!(email_address: "x@example.com").hours_threshold_pct
  end

  test "create with invalid data re-renders the form" do
    assert_no_difference "User.count" do
      post registration_path, params: { user: { email_address: "x@example.com", password: "motdepasse", password_confirmation: "autre" } }
    end

    assert_response :unprocessable_entity
    assert_nil cookies[:session_id]
  end
end
