require "test_helper"

class PasswordsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = User.take }

  test "new" do
    get new_password_path
    assert_response :success
  end

  test "create" do
    post passwords_path, params: { email_address: @user.email_address }
    assert_enqueued_email_with PasswordsMailer, :reset, args: [ @user ]
    assert_redirected_to new_session_path

    follow_redirect!
    assert_flash "e-mail de réinitialisation"
  end

  test "create for an unknown user redirects but sends no mail" do
    post passwords_path, params: { email_address: "missing-user@example.com" }
    assert_enqueued_emails 0
    assert_redirected_to new_session_path

    follow_redirect!
    assert_flash "e-mail de réinitialisation"
  end

  test "edit" do
    get edit_password_path(@user.password_reset_token)
    assert_response :success
  end

  test "edit with invalid password reset token" do
    get edit_password_path("invalid token")
    assert_redirected_to new_password_path

    follow_redirect!
    assert_flash "invalide ou a expiré"
  end

  test "update" do
    assert_changes -> { @user.reload.password_digest } do
      put password_path(@user.password_reset_token), params: { password: "nouveaumdp", password_confirmation: "nouveaumdp" }
      assert_redirected_to new_session_path
    end

    follow_redirect!
    assert_flash "Mot de passe modifié"
  end

  test "update with a too short password" do
    token = @user.password_reset_token
    assert_no_changes -> { @user.reload.password_digest } do
      put password_path(token), params: { password: "court", password_confirmation: "court" }
      assert_redirected_to edit_password_path(token)
    end
  end

  test "update with non matching passwords" do
    token = @user.password_reset_token
    assert_no_changes -> { @user.reload.password_digest } do
      put password_path(token), params: { password: "motdepasse", password_confirmation: "different" }
      assert_redirected_to edit_password_path(token)
    end

    follow_redirect!
    assert_flash "Confirmation du mot de passe"
  end

  private
    def assert_flash(text)
      assert_select ".flash", /#{text}/
    end
end
