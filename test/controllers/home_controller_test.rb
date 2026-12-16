require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  setup { travel_to Date.new(2026, 12, 12) }

  test "redirects guests to sign in" do
    get root_path
    assert_redirected_to new_session_path
  end

  test "shows the home page to signed in users" do
    sign_in_as users(:one)
    get root_path
    assert_response :success
    assert_select "h1", "Tableau de bord"
  end

  test "lists the user's boats only" do
    sign_in_as users(:one)
    get root_path

    assert_equal [ "Alizé", "Goéland" ], css_select(".boat-card__name").map(&:text)
    assert_no_match "Mistral", response.body
  end

  test "shows the fleet first, right under the title" do
    sign_in_as users(:one)
    get root_path

    sections = css_select("main section[aria-labelledby]").map { |s| s["aria-labelledby"] }
    assert_equal "fleet-title", sections.first
    assert_select "#fleet-title", "Ma flotte"
    assert_select "section[aria-labelledby=fleet-title] a[href='#{new_boat_path}']", "Ajouter un bateau"
  end

  test "dashboard: tiles, overdue, due soon and upcoming tasks, engine hours" do
    sign_in_as users(:one)
    get root_path

    assert_select ".gb-stat--danger", text: /1[[:space:]]*En retard/
    assert_select ".gb-stat--warning", text: /1[[:space:]]*Sous 30 jours/
    assert_select ".gb-stat--neutral", text: /1[[:space:]]*À venir/

    assert_select "#overdue .gb-task", 1 do
      assert_select ".gb-task__title", "Vidange huile moteur"
      assert_select ".gb-task__meta", "Alizé · Moteur bâbord · tous les 12 mois ou 200 h"
      assert_select ".gb-pill--danger", "En retard · 22 j"
    end
    assert_select "#due_soon .gb-pill--warning", "Dans 20 j"
    assert_select "#upcoming .gb-pill--neutral", "15 octobre 2027"

    assert_select ".gb-hours", 3 # two engines on Alizé, the outboard of Goéland
    assert_select ".gb-hours__eq", "Alizé · Moteur bâbord · Yanmar 3YM30"

    assert_select "#stock-title", "Pièces à commander"
    assert_select ".gb-part .gb-task__title", "Huile 15W40"
    assert_select "a[href='#{parts_path(anchor: "to-buy")}']", "Ouvrir le stock"
  end

  test "filters by boat and by system" do
    sign_in_as users(:one)

    get root_path(category: "standing_rigging")
    assert_select ".gb-task:not(.gb-part)", 1
    assert_select ".gb-task__title", "Contrôle gréement dormant"

    get root_path(boat_id: boats(:goeland).id)
    assert_select ".gb-task:not(.gb-part)", 0
    assert_select ".card", /Aucune tâche ouverte pour ce filtre/

    get root_path(boat_id: boats(:other_users_boat).id)
    assert_select ".gb-task:not(.gb-part)", 3 # filter ignored: not one of this user's boats
  end

  test "shows the first upcoming tasks, then all of them on demand" do
    sign_in_as users(:one)
    plan = maintenance_plans(:rigging_check)
    6.times { |index| plan.equipment.maintenance_plans.create!(title: "Contrôle #{index}", interval_months: 24) }

    get root_path
    assert_select "#upcoming .gb-task", 5
    assert_select "#upcoming a", "Voir les 7 tâches à venir"

    get root_path(upcoming: "all")
    assert_select "#upcoming .gb-task", 7
  end

  test "invites a new user to add a boat" do
    sign_in_as users(:two)
    users(:two).boats.destroy_all
    get root_path

    assert_select "a.gb-btn--primary[href='#{new_boat_path}']", "Ajouter un bateau"
  end

  test "+ Intervention: asks for the boat, or goes to the boat filtered" do
    sign_in_as users(:one)

    get root_path
    assert_select ".fab-dock a[href='#{new_intervention_path}']", /Intervention/

    get root_path(boat_id: boats(:alize).id)
    assert_select ".fab-dock a[href='#{new_boat_intervention_path(boats(:alize))}']"

    users(:one).boats.destroy_all
    get root_path
    assert_select ".fab-dock", 0
  end

  test "a new account is welcomed with what to do first" do
    sign_in_as User.create!(email_address: "nouveau@example.com", password: "motdepasse")
    get root_path

    assert_select ".empty-state .empty-state__title", "Bienvenue à bord"
    assert_select ".empty-state a.gb-btn--primary[href=?]", new_boat_path, "Ajouter un bateau"
    assert_select ".first-steps li", 3
  end
end
