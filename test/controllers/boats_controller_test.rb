require "test_helper"

class BoatsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "guests are sent to sign in" do
    sign_out
    get boat_path(boats(:alize))
    assert_redirected_to new_session_path
  end

  test "new" do
    get new_boat_path
    assert_response :success
    assert_select "input[type=radio][name='boat[kind]'][value=sailboat][checked]"
    assert_select "input[type=radio][name='outfitting[boat_model_id]'][value='#{catalog_boat_models(:sailboat).id}'][checked]"
    assert_select "input[type=checkbox][name='outfitting[equipment_model_ids][]'][value='#{catalog_equipment_models(:sailboat_mainsail).id}'][checked]"
    assert_select "input[type=checkbox][value='#{catalog_equipment_models(:sailboat_spinnaker).id}']:not([checked])"
  end

  test "create from a template copies the checked equipment" do
    items = %i[sailboat_propulsion sailboat_engine sailboat_sails sailboat_mainsail].map { |name| catalog_equipment_models(name).id }
    post boats_path, params: {
      boat: { kind: "sailboat", name: "Kraken" },
      outfitting: { boat_model_id: catalog_boat_models(:sailboat).id, engine_count: "2", equipment_model_ids: [ "", *items ] }
    }

    boat = users(:one).boats.find_by!(name: "Kraken")
    assert_redirected_to boat_path(boat)
    assert_equal [ "Grand-voile", "Moteur bâbord", "Moteur tribord", "Propulsion", "Voiles" ], boat.equipment.map(&:display_name).sort
  end

  test "create from a template with an engine of the catalog" do
    items = %i[sailboat_propulsion sailboat_engine].map { |name| catalog_equipment_models(name).id }
    post boats_path, params: {
      boat: { kind: "sailboat", name: "Kraken" },
      outfitting: { boat_model_id: catalog_boat_models(:sailboat).id, engine_count: "1",
        engine_model_id: catalog_products(:volvo_d2_40).id, equipment_model_ids: [ "", *items ] }
    }

    engine = users(:one).boats.find_by!(name: "Kraken").equipment.find_by!(name: "Moteur")
    assert_equal "Volvo Penta D2-40", engine.make_and_model
    assert_equal [ "Vidange huile moteur et filtre à huile" ], engine.maintenance_plans.map(&:title)
  end

  test "create with errors keeps the template choice" do
    engine_model = catalog_products(:volvo_d2_40)
    item = catalog_equipment_models(:sailboat_spinnaker).id
    post boats_path, params: {
      boat: { kind: "sailboat", name: "" },
      outfitting: { boat_model_id: catalog_boat_models(:sailboat).id, engine_count: "2", engine_model_id: engine_model.id,
        equipment_model_ids: [ "", item ] }
    }

    assert_response :unprocessable_entity
    assert_select "input[type=checkbox][value='#{item}'][checked]"
    assert_select "input[type=checkbox][value='#{catalog_equipment_models(:sailboat_mainsail).id}']:not([checked])"
    assert_select "input[type=radio][name='outfitting[engine_count]'][value='2'][checked]"
    assert_select "select[name='outfitting[engine_model_id]'] option[selected][value='#{engine_model.id}']"
  end

  test "create" do
    assert_difference -> { users(:one).boats.count } do
      post boats_path, params: { boat: { kind: "sailboat", name: "Kraken", builder: "Jeanneau", year: 2012, length_m: "9.95" } }
    end

    boat = users(:one).boats.find_by!(name: "Kraken")
    assert_redirected_to boat_path(boat)
    assert_equal 9.95, boat.length_m
  end

  test "create with errors" do
    assert_no_difference -> { Boat.count } do
      post boats_path, params: { boat: { kind: "sailboat", name: "" } }
    end
    assert_response :unprocessable_entity
    assert_select ".form-errors"
  end

  test "show lists hour meters and the equipment tree" do
    get boat_path(boats(:alize))

    assert_response :success
    assert_select "h1", "Alizé"
    assert_select ".gb-hours", 2
    assert_select ".gb-hours__eq", "Moteur bâbord · Yanmar 3YM30"
    assert_select ".tree .tree .tree__name", text: "Turbine"
  end

  test "show has the equipment tree in a sidebar, the boat as the current page" do
    get boat_path(boats(:alize))

    assert_select ".app-frame--sidebar aside.app-sidebar nav.sidebar[aria-label='Équipements de Alizé']" do
      assert_select ".sidebar__boat[aria-current=page][href=?]", boat_path(boats(:alize))
      assert_select ".tree .tree .tree__name", text: "Moteur bâbord"
      assert_select ".tree .tree .tree .tree__name", text: "Turbine"
      # Only the top-level systems show, their branches folded.
      assert_select "div[hidden] .tree__name", text: "Moteur bâbord"
      assert_select "button.sidebar__toggle[aria-expanded=true]", 0
      assert_select "button.sidebar__toggle[aria-expanded=false]", 2 # Propulsion, Moteur bâbord
      assert_select ".tree__item[aria-current]", 0
      assert_select ".tree__meta", 0
      assert_select "a.sidebar__add[href=?]", new_boat_equipment_path(boats(:alize))
    end
    assert_select ".app-frame--sidebar .app-sidebar__resizer[role=separator][aria-controls=app-sidebar][aria-valuemin='240'][aria-valuemax='560'][aria-valuenow='304']"
    # The tree of the page itself is hidden on large screens, not duplicated in the markup of the sidebar.
    assert_select "main .section--sidebar-duplicate .tree__meta", minimum: 1
  end

  test "the sidebar of a boat without equipment says so" do
    boats(:goeland).equipment.destroy_all
    get boat_path(boats(:goeland))

    assert_select ".app-sidebar .tree", 0
    assert_select ".app-sidebar .sidebar__empty", "Aucun équipement."
  end

  test "pages outside a boat have no sidebar" do
    get root_path

    assert_select ".app-frame"
    assert_select ".app-frame--sidebar", 0
    assert_select ".app-sidebar", 0
    assert_select ".app-sidebar__resizer", 0
  end

  test "show summarizes the schedule" do
    travel_to Date.new(2026, 12, 12)
    get boat_path(boats(:alize))

    assert_select ".gb-stat--danger .gb-stat__n", "1"
    assert_select ".gb-task", 2 # overdue and due soon
    assert_select "a[href='#{boat_maintenance_tasks_path(boats(:alize))}']", "Voir l'échéancier"
  end

  test "season dates are set by day and month" do
    get edit_boat_path(boats(:alize))
    assert_select "select[name='boat[wintering_on(3i)]'] option[selected][value='15']"
    assert_select "select[name='boat[wintering_on(2i)]'] option[selected][value='10']"

    patch boat_path(boats(:alize)), params: { boat: {
      "wintering_on(1i)" => "2000", "wintering_on(2i)" => "11", "wintering_on(3i)" => "2",
      "recommissioning_on(1i)" => "2000", "recommissioning_on(2i)" => "3", "recommissioning_on(3i)" => "20"
    } }

    boat = boats(:alize).reload
    assert_equal Date.new(2000, 11, 2), boat.wintering_on
    assert_equal Date.new(2000, 3, 20), boat.recommissioning_on
  end

  test "update" do
    patch boat_path(boats(:alize)), params: { boat: { home_port: "Lorient" } }

    assert_redirected_to boat_path(boats(:alize))
    assert_equal "Lorient", boats(:alize).reload.home_port
  end

  test "destroy" do
    assert_difference -> { Boat.count }, -1 do
      delete boat_path(boats(:alize))
    end
    assert_redirected_to root_path
  end

  test "another account's boat is not found" do
    get boat_path(boats(:other_users_boat))
    assert_response :not_found

    patch boat_path(boats(:other_users_boat)), params: { boat: { name: "Pirate" } }
    assert_response :not_found

    assert_no_difference -> { Boat.count } do
      delete boat_path(boats(:other_users_boat))
    end
    assert_response :not_found
  end

  test "a photo of the boat, shown on its page, then removed" do
    boat = boats(:alize)

    patch boat_path(boat), params: { boat: { photo: fixture_file_upload("photo.jpg", "image/jpeg") } }
    assert boat.reload.photo.attached?

    get boat_path(boat)
    assert_select "img.boat-cover[alt='Photo de Alizé']"

    patch boat_path(boat), params: { boat: { name: "Alizé II" } }
    assert boat.reload.photo.attached?, "an empty file field keeps the photo"

    patch boat_path(boat), params: { boat: { remove_photo: "1" } }
    assert_not boat.reload.photo.attached?
  end

  test "show: the latest interventions and a report fault button" do
    get boat_path(boats(:alize))

    assert_select "#journal-title + .task-list .gb-entry", 3
    assert_select "a[href='#{new_boat_maintenance_task_path(boats(:alize))}']", "Signaler une panne"
    assert_select ".fab-dock a[href='#{new_boat_intervention_path(boats(:alize))}']"
  end
end
