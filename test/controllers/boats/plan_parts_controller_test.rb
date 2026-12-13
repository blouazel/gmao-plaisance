require "test_helper"

class Boats::PlanPartsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @boat, @engine, @plan = boats(:alize), equipment(:port_engine), maintenance_plans(:oil_change)
  end

  test "create with a part of the stock" do
    assert_difference -> { @plan.plan_parts.count } do
      post boat_equipment_maintenance_plan_plan_parts_path(@boat, @engine, @plan),
        params: { plan_part: { part_id: parts(:impeller).id, quantity: "1" } }
    end
    assert_redirected_to boat_equipment_maintenance_plan_path(@boat, @engine, @plan, anchor: "parts")
    assert_equal "Pièce ajoutée : Turbine Jabsco.", flash[:notice]
  end

  test "create with a new part adds it to the common stock" do
    assert_difference -> { @plan.plan_parts.count } => 1, -> { users(:one).parts.count } => 1 do
      post boat_equipment_maintenance_plan_plan_parts_path(@boat, @engine, @plan),
        params: { plan_part: { part_id: "", new_part_name: "Joint de bouchon de vidange", new_part_unit: "piece", quantity: "1" } }
    end
    assert users(:one).parts.find_by!(name: "Joint de bouchon de vidange").common?
  end

  test "create with errors" do
    assert_no_difference -> { PlanPart.count } do
      post boat_equipment_maintenance_plan_plan_parts_path(@boat, @engine, @plan), params: { plan_part: { part_id: "", new_part_name: "", quantity: "0" } }
    end
    assert_response :unprocessable_entity
    assert_select ".form-errors", /Quantité/
    assert_select ".form-errors", /Pièce à choisir dans le stock/
  end

  test "a part of another boat or another account is out of reach" do
    post boat_equipment_maintenance_plan_plan_parts_path(@boat, @engine, @plan), params: { plan_part: { part_id: parts(:shaft_anode).id, quantity: "1" } }
    assert_response :not_found

    post boat_equipment_maintenance_plan_plan_parts_path(@boat, @engine, @plan), params: { plan_part: { part_id: parts(:mistral_oil).id, quantity: "1" } }
    assert_response :not_found
  end

  test "destroy keeps the part in the stock" do
    assert_difference -> { @plan.plan_parts.count }, -1 do
      delete boat_equipment_maintenance_plan_plan_part_path(@boat, @engine, @plan, plan_parts(:oil))
    end
    assert Part.exists?(parts(:oil).id)
  end

  test "plans of another account are out of reach" do
    other_plan = maintenance_plans(:mistral_oil_change)

    post boat_equipment_maintenance_plan_plan_parts_path(@boat, @engine, other_plan), params: { plan_part: { new_part_name: "Huile", quantity: "1" } }
    assert_response :not_found
  end
end
