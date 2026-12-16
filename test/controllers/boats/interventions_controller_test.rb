require "test_helper"

class Boats::InterventionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    travel_to Date.new(2026, 12, 12)
    @boat, @task = boats(:alize), maintenance_tasks(:oil_change)
  end

  test "index: the journal by year, with the labor cost of each year" do
    get boat_interventions_path(@boat)

    assert_response :success
    assert_equal %w[ 2026 2025 ], css_select(".year-head h2").map(&:text)
    assert_select "#year-2026 + p", "2 interventions · main d'œuvre 505,50 €"
    assert_select ".gb-entry", 3
    assert_select ".gb-entry__title", "Remplacement de la turbine"
    assert_select ".gb-entry__meta", "Turbine · Chantier du port (professionnel)"
    assert_select ".gb-entry__cost", "185,00 €"
    assert_select ".fab-dock a[href='#{new_boat_intervention_path(@boat)}']", /Intervention/
  end

  test "index: the history of an equipment includes its sub-equipment" do
    get boat_interventions_path(@boat, equipment_id: equipment(:port_engine).id)

    assert_select ".gb-entry", 2
    assert_select ".gb-entry__title", { text: "Contrôle gréement dormant", count: 0 }
    assert_select ".gb-entry__meta", "Moi" # its own: the equipment is not repeated
    assert_select ".gb-entry__meta", "Turbine · Chantier du port (professionnel)"
  end

  test "new free intervention, from an equipment" do
    get new_boat_intervention_path(@boat, equipment_id: equipment(:port_engine).id)

    assert_response :success
    assert_select "select[name='intervention[maintenance_task_id]'] option[selected][value='']", "Autre (non prévue)"
    assert_select "select[name='intervention[maintenance_task_id]'] option[value!='']", 3 # all the open tasks, filtered by the browser
    assert_select "option[value='#{maintenance_tasks(:oil_change).id}'][data-equipment='Moteur bâbord']" \
      "[data-equipment-ids='#{[ equipment(:port_engine).id, equipment(:impeller).id ].to_json}']"
    assert_select "input[type=hidden][name='intervention[equipment_id]'][value='#{equipment(:port_engine).id}']"
    assert_select "select#intervention_equipment_id_1 option[selected]", "Moteur bâbord" # Propulsion > Moteur bâbord
    assert_select "input[name='intervention[performed_on]'][value='2026-12-12']"
    assert_select "input[name='intervention[hours]'][value='1248']"
  end

  test "new from a task: the task is chosen, its parts are listed" do
    get new_boat_intervention_path(@boat, maintenance_task_id: @task.id)

    assert_response :success
    assert_select "h1", "Enregistrer une intervention"
    assert_select "select[name='intervention[maintenance_task_id]'] option[selected][value='#{@task.id}']"
    assert_select "input[name='intervention[hours]'][value='1248'][required]"
    assert_select "input[name='intervention[title]'][value='Vidange huile moteur']"
    assert_select "option[value='#{@task.id}'][data-title='Vidange huile moteur']"
    assert_select "ul.parts[data-conditional-when='#{@task.id}'] .parts__row", 2
    assert_select "ul.parts[data-conditional-when='#{@task.id}'] input[name$='[used_quantity]'][value='5.5']"
    assert_select "select[name='intervention[stock_movements_attributes][0][part_id]'] optgroup[label='Alizé'] option", 1
  end

  test "create from a task takes the parts used out of the stock" do
    post boat_interventions_path(@boat), params: { intervention: {
      maintenance_task_id: @task.id, title: "Vidange huile moteur", performed_on: "2026-12-10", hours: "1250", performed_by: "owner",
      stock_movements_attributes: {
        "0" => { part_id: parts(:impeller).id, used_quantity: "1" },
        "1" => { part_id: parts(:oil_filter).id, used_quantity: "1" },
        "2" => { part_id: parts(:oil).id, used_quantity: "" }
      }
    } }

    intervention = @task.reload.intervention
    assert_redirected_to boat_intervention_path(@boat, intervention)
    assert_equal [ parts(:impeller), parts(:oil_filter) ], intervention.stock_movements.map(&:part).sort_by(&:name).reverse
    assert_equal [ 0, 1, 3 ], [ parts(:impeller), parts(:oil_filter), parts(:oil) ].map { |part| part.reload.quantity_on_hand }

    follow_redirect!
    assert_select "h2", "Pièces utilisées"
    assert_select ".parts__row", 2
  end

  test "a part of another account cannot be used" do
    assert_no_difference -> { StockMovement.count } do
      post boat_interventions_path(@boat), params: { intervention: {
        equipment_id: equipment(:rigging).id, title: "Test", performed_on: "2026-12-10",
        stock_movements_attributes: { "0" => { part_id: parts(:mistral_oil).id, used_quantity: "1" } }
      } }
    end
    assert_response :unprocessable_entity
    assert_equal 10, parts(:mistral_oil).reload.quantity_on_hand
  end

  test "edit lists the parts used, a quantity emptied gives the part back" do
    intervention = interventions(:oil_change_last_year)
    get edit_boat_intervention_path(@boat, intervention)
    assert_select ".parts__row", 2

    patch boat_intervention_path(@boat, intervention), params: { intervention: {
      stock_movements_attributes: { "1" => { id: stock_movements(:oil_filter_used).id, part_id: parts(:oil_filter).id, used_quantity: "" } }
    } }
    assert_equal 3, parts(:oil_filter).reload.quantity_on_hand
  end

  test "create a free intervention with photos and an invoice" do
    assert_difference -> { @boat.interventions.count } do
      post boat_interventions_path(@boat), params: { intervention: {
        equipment_id: equipment(:rigging).id, title: "Changement des ridoirs", performed_on: "2026-12-01",
        performed_by: "professional", provider_name: "Gréement Services", labor_cost: "240,00", notes: "Ridoirs inox",
        photos: [ fixture_file_upload("photo.jpg", "image/jpeg") ], invoices: [ fixture_file_upload("invoice.pdf", "application/pdf") ]
      } }
    end

    intervention = @boat.interventions.first
    assert_redirected_to boat_intervention_path(@boat, intervention)
    assert_equal "Intervention enregistrée : Changement des ridoirs.", flash[:notice]
    assert_equal 24000, intervention.labor_cost_cents
    assert_nil intervention.maintenance_task
    assert intervention.photos.attached?
    assert_equal "invoice.pdf", intervention.invoices.first.filename.to_s
  end

  test "the price of an equipment only comes with a replacement" do
    get new_boat_intervention_path(@boat)
    assert_select "input[name='intervention[equipment_price]']", 0

    post boat_interventions_path(@boat), params: { intervention: {
      equipment_id: equipment(:rigging).id, title: "Changement des ridoirs", performed_on: "2026-12-01", equipment_price: "300"
    } }
    assert_nil @boat.interventions.first.equipment_price_cents

    patch boat_intervention_path(@boat, interventions(:rigging_inspection)), params: { intervention: { equipment_price: "300" } }
    assert_nil interventions(:rigging_inspection).reload.equipment_price_cents
  end

  test "create closing a task: the next one is opened" do
    assert_difference -> { Intervention.count } do
      assert_no_difference -> { MaintenanceTask.open.count } do
        post boat_interventions_path(@boat), params: { intervention: {
          maintenance_task_id: @task.id, equipment_id: equipment(:rigging).id, title: "Vidange et filtre à gazole",
          performed_on: "2026-12-10", hours: "1250", performed_by: "owner"
        } }
      end
    end

    intervention = Intervention.last
    assert_redirected_to boat_intervention_path(@boat, intervention)
    assert @task.reload.done?
    assert_equal [ equipment(:port_engine), "Vidange et filtre à gazole" ], [ intervention.equipment, intervention.title ]
    assert_equal "Vidange et filtre à gazole : fait. Prochaine échéance : 10 décembre 2027 ou 1 450 h.", flash[:notice]

    follow_redirect!
    assert_select ".details a", "10 décembre 2027 ou 1 450 h"
  end

  test "create with errors keeps the task chosen" do
    post boat_interventions_path(@boat), params: { intervention: { maintenance_task_id: @task.id, performed_on: "2026-12-10", hours: "" } }

    assert_response :unprocessable_entity
    assert_select ".form-errors", /Heures relevées/
    assert_select "select[name='intervention[maintenance_task_id]'] option[selected][value='#{@task.id}']"
    assert @task.reload.open?
  end

  test "create with a bad file" do
    assert_no_difference -> { Intervention.count } do
      post boat_interventions_path(@boat), params: { intervention: {
        equipment_id: equipment(:rigging).id, title: "Ridoirs", performed_on: "2026-12-01",
        invoices: [ fixture_file_upload("notes.txt", "text/plain") ]
      } }
    end

    assert_response :unprocessable_entity
    assert_select ".form-errors", /notes.txt : format non accepté/
  end

  test "a closed task cannot be closed again" do
    post boat_interventions_path(@boat), params: { intervention: {
      maintenance_task_id: maintenance_tasks(:oil_change_last_year).id, performed_on: "2026-12-10", hours: "1250"
    } }

    assert_response :unprocessable_entity
    assert_select ".form-errors", /déjà close/
  end

  test "show" do
    intervention = interventions(:impeller_replacement)
    intervention.photos.attach(fixture_file_upload("photo.jpg", "image/jpeg"))
    intervention.invoices.attach(fixture_file_upload("invoice.pdf", "application/pdf"))

    get boat_intervention_path(@boat, intervention)

    assert_response :success
    assert_select "h1", "Remplacement de la turbine"
    assert_select ".details dd", "14 juin 2026"
    assert_select ".details dd", "185,00 €"
    assert_select ".details dd", "Chantier du port (professionnel)"
    assert_select ".prose", /fendue/
    assert_select ".photo-grid img[alt='photo.jpg']"
    assert_select ".file-list__name", "invoice.pdf"
  end

  test "show an intervention done by the owner: no labor, even one saved before" do
    interventions(:oil_change_last_year).update_column(:labor_cost_cents, 9000)

    get boat_intervention_path(@boat, interventions(:oil_change_last_year))

    assert_select ".details dd", "Moi"
    assert_select ".details dt", { text: "Main d'œuvre", count: 0 }
    assert_select ".details dd", { text: "90,00 €", count: 0 }
  end

  test "update: done by the owner, the provider and the labor are dropped" do
    intervention = interventions(:impeller_replacement)

    patch boat_intervention_path(@boat, intervention), params: { intervention: {
      performed_by: "owner", provider_name: "Chantier du port", labor_cost: "190"
    } }

    assert_redirected_to boat_intervention_path(@boat, intervention)
    intervention.reload
    assert intervention.owner?
    assert_nil intervention.provider_name
    assert_nil intervention.labor_cost_cents
  end

  test "show an intervention that closed a task" do
    get boat_intervention_path(@boat, interventions(:oil_change_last_year))

    assert_select ".details dd a[href='#{boat_maintenance_task_path(@boat, maintenance_tasks(:oil_change_last_year))}']", "Vidange huile moteur"
    # The open oil change is counted from this intervention.
    assert_select ".details dd a", "20 novembre 2026 ou 1\u00A0200\u00A0h"
  end

  test "show an older intervention of a plan: no next due date" do
    MaintenanceTask::Completion.new(maintenance_tasks(:oil_change), performed_on: Date.new(2026, 12, 10), hours: 1250).call

    get boat_intervention_path(@boat, interventions(:oil_change_last_year))

    assert_select ".details dt", { text: "Prochaine échéance", count: 0 }
  end

  test "update: everything can be corrected, new files are added to the existing ones" do
    intervention = interventions(:impeller_replacement)
    intervention.photos.attach(fixture_file_upload("photo.jpg", "image/jpeg"))

    patch boat_intervention_path(@boat, intervention), params: { intervention: {
      title: "Turbine neuve", performed_on: "2026-06-12", equipment_id: equipment(:starboard_engine).id, hours: "1100",
      labor_cost: "190", performed_by: "professional", provider_name: "Gréement Services", photos: [ fixture_file_upload("photo.jpg", "image/jpeg") ]
    } }

    assert_redirected_to boat_intervention_path(@boat, intervention)
    assert_equal "Intervention enregistrée.", flash[:notice]
    intervention.reload
    assert_equal [ "Turbine neuve", Date.new(2026, 6, 12), equipment(:starboard_engine), 1100, 19000 ],
      [ intervention.title, intervention.performed_on, intervention.equipment, intervention.hours, intervention.labor_cost_cents ]
    assert_equal "Gréement Services", intervention.provider_name
    assert_equal 2, intervention.photos.count
    assert_equal [ Date.new(2026, 6, 12), 1100 ], [ intervention.hour_meter_reading.read_on, intervention.hour_meter_reading.hours ]
  end

  test "update the date and hours of an intervention that closed a task: the next due date follows" do
    post boat_interventions_path(@boat), params: { intervention: { maintenance_task_id: @task.id, performed_on: "2026-12-10", hours: "1250" } }
    intervention = Intervention.last

    get edit_boat_intervention_path(@boat, intervention)
    assert_select "input[name='intervention[equipment_id]']", 0
    assert_select ".gb-cascade", 0
    assert_select ".field__hint", "Équipement : Moteur bâbord (celui de la tâche)."

    patch boat_intervention_path(@boat, intervention), params: { intervention: {
      performed_on: "2026-12-08", hours: "1255", equipment_id: equipment(:starboard_engine).id, title: "Vidange complète"
    } }

    assert_equal "Intervention enregistrée. Prochaine échéance recalculée : 8 décembre 2027 ou 1\u00A0455\u00A0h.", flash[:notice]
    assert_equal [ equipment(:port_engine), "Vidange complète" ], [ intervention.reload.equipment, intervention.title ]
    next_task = maintenance_plans(:oil_change).open_task
    assert_equal [ Date.new(2026, 12, 8), 1255, Date.new(2027, 12, 8), 1455 ],
      [ next_task.baseline_on, next_task.baseline_hours, next_task.due_on, next_task.due_hours ]
  end

  test "update with errors" do
    patch boat_intervention_path(@boat, interventions(:oil_change_last_year)), params: { intervention: { hours: "", performed_on: "2027-01-01" } }

    assert_response :unprocessable_entity
    assert_select ".form-errors", /Heures relevées/
    assert_select ".form-errors", /futur/
  end

  test "update: an empty file field keeps the files" do
    intervention = interventions(:impeller_replacement)
    intervention.invoices.attach(fixture_file_upload("invoice.pdf", "application/pdf"))

    patch boat_intervention_path(@boat, intervention), params: { intervention: { notes: "", invoices: [ "" ] } }

    assert_equal 1, intervention.reload.invoices.count
    assert_nil intervention.notes
  end

  test "destroy a free intervention only" do
    assert_difference -> { Intervention.count }, -1 do
      delete boat_intervention_path(@boat, interventions(:impeller_replacement))
    end
    assert_redirected_to boat_interventions_path(@boat)

    assert_no_difference -> { Intervention.count } do
      delete boat_intervention_path(@boat, interventions(:oil_change_last_year))
    end
    assert_response :unprocessable_entity
  end

  test "interventions, tasks and equipment of another account are out of reach" do
    get boat_interventions_path(boats(:other_users_boat))
    assert_response :not_found

    get boat_intervention_path(@boat, interventions(:mistral_service))
    assert_response :not_found

    post boat_interventions_path(@boat), params: { intervention: { maintenance_task_id: maintenance_tasks(:mistral_oil_change).id, performed_on: "2026-12-10", hours: "320" } }
    assert_response :not_found
    assert maintenance_tasks(:mistral_oil_change).reload.open?

    post boat_interventions_path(@boat), params: { intervention: { equipment_id: equipment(:mistral_engine).id, title: "x", performed_on: "2026-12-10" } }
    assert_response :not_found
  end
end
