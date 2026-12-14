require "test_helper"

class PwaTest < ActionDispatch::IntegrationTest
  test "the service worker keeps an offline page" do
    get pwa_service_worker_path(format: :js)

    assert_response :success
    assert_includes response.body, "/offline.html"
  end

  test "the offline page explains what happens" do
    assert_includes Rails.public_path.join("offline.html").read, "Hors connexion"
  end

  test "the manifest names the app" do
    get pwa_manifest_path(format: :json)
    assert_equal "GMAO Plaisance", response.parsed_body["name"]
  end

  test "every page starts with a link to skip to the content" do
    get new_session_path
    assert_select "body > a.skip-link[href='#main']:first-child", "Aller au contenu"
    assert_select "main#main"
    assert_select ".offline-banner[hidden][role=status]"
  end
end
