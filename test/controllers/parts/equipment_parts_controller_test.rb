require "test_helper"

class Parts::EquipmentPartsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
  end

  test "the part page lists its equipment and offers the others" do
    get part_path(parts(:impeller))
    assert_select "#equipment li", /Turbine.*Alizé/m
    assert_select "#equipment select option[disabled][value=?]", equipment(:impeller).id.to_s
    # A part of Alizé only fits her equipment.
    assert_select "#equipment select option[value=?]", equipment(:outboard).id.to_s, count: 0

    get part_path(parts(:oil_filter))
    assert_select "#equipment select option[value=?]", equipment(:outboard).id.to_s
  end

  test "create" do
    assert_difference -> { parts(:oil_filter).equipment.count } do
      post part_equipment_parts_path(parts(:oil_filter)), params: { equipment_part: { equipment_id: equipment(:outboard).id } }
    end
    assert_redirected_to part_path(parts(:oil_filter), anchor: "equipment")
    assert_equal "Pièce rattachée à Hors-bord.", flash[:notice]
  end

  test "create without equipment" do
    assert_no_difference -> { EquipmentPart.count } do
      post part_equipment_parts_path(parts(:oil_filter)), params: { equipment_part: { equipment_id: "" } }
    end
    assert_equal "Choisissez l'équipement.", flash[:alert]
  end

  test "equipment of another boat or another account is out of reach" do
    assert_no_difference -> { EquipmentPart.count } do
      post part_equipment_parts_path(parts(:impeller)), params: { equipment_part: { equipment_id: equipment(:outboard).id } }
      post part_equipment_parts_path(parts(:oil_filter)), params: { equipment_part: { equipment_id: equipment(:mistral_engine).id } }
    end
  end

  test "attaching twice is refused" do
    post part_equipment_parts_path(parts(:impeller)), params: { equipment_part: { equipment_id: equipment(:impeller).id } }
    assert_match(/déjà rattachée/, flash[:alert])
  end

  test "destroy keeps the part and the equipment" do
    assert_difference -> { EquipmentPart.count }, -1 do
      delete part_equipment_part_path(parts(:impeller), equipment_parts(:impeller))
    end
    assert_redirected_to part_path(parts(:impeller), anchor: "equipment")
    assert Equipment.exists?(equipment(:impeller).id)
  end

  test "parts of another account are out of reach" do
    post part_equipment_parts_path(parts(:mistral_oil)), params: { equipment_part: { equipment_id: equipment(:mistral_engine).id } }
    assert_response :not_found
  end
end
