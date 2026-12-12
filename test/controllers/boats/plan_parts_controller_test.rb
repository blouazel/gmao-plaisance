require "test_helper"

class Boats::PlanPartsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @boat, @engine, @plan = boats(:alize), equipment(:port_engine), maintenance_plans(:oil_change)
  end

  test "create" do
    assert_difference -> { @plan.plan_parts.count } do
      post boat_equipment_maintenance_plan_plan_parts_path(@boat, @engine, @plan),
        params: { plan_part: { name: "Joint de bouchon de vidange", quantity: "1", unit: "piece" } }
    end
    assert_redirected_to boat_equipment_maintenance_plan_path(@boat, @engine, @plan, anchor: "parts")
  end

  test "create with errors" do
    assert_no_difference -> { PlanPart.count } do
      post boat_equipment_maintenance_plan_plan_parts_path(@boat, @engine, @plan), params: { plan_part: { name: "Huile", quantity: "0" } }
    end
    assert_response :unprocessable_entity
    assert_select ".form-errors", /Quantité/
  end

  test "destroy" do
    assert_difference -> { @plan.plan_parts.count }, -1 do
      delete boat_equipment_maintenance_plan_plan_part_path(@boat, @engine, @plan, plan_parts(:oil))
    end
  end

  test "parts of another account are out of reach" do
    other_plan = maintenance_plans(:mistral_oil_change)

    post boat_equipment_maintenance_plan_plan_parts_path(@boat, @engine, other_plan), params: { plan_part: { name: "Huile", quantity: "1" } }
    assert_response :not_found
  end
end
