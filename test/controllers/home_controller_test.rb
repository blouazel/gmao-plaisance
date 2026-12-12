require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "redirects guests to sign in" do
    get root_path
    assert_redirected_to new_session_path
  end

  test "shows the home page to signed in users" do
    sign_in_as users(:one)
    get root_path
    assert_response :success
    assert_match users(:one).email_address, response.body
  end

  test "lists the user's boats only, with their engine hours" do
    sign_in_as users(:one)
    get root_path

    assert_equal [ "Alizé", "Goéland" ], css_select(".boat-card__name").map(&:text)
    assert_select ".boat-card__hours", text: /Moteur bâbord[[:space:]]*1[[:space:]]248[[:space:]]h/
    assert_no_match "Mistral", response.body
  end

  test "invites a new user to add a boat" do
    sign_in_as users(:two)
    users(:two).boats.destroy_all
    get root_path

    assert_select "a.gb-btn--primary[href='#{new_boat_path}']", "Ajouter un bateau"
  end
end
