require "test_helper"

class Boats::Equipment::PartsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @boat, @engine = boats(:alize), equipment(:port_engine)
  end

  test "the equipment page lists its spare parts and those of its plans" do
    get boat_equipment_path(@boat, equipment(:impeller))
    assert_select "#spare-parts li", /Turbine Jabsco/
    assert_select "#spare-parts form[action=?]", boat_equipment_parts_path(@boat, equipment(:impeller))

    get boat_equipment_path(@boat, @engine)
    assert_select "#spare-parts li", /Filtre à huile.*Prévue dans : Vidange huile moteur/m
  end

  test "create with a part of the stock" do
    assert_difference -> { @engine.equipment_parts.count } do
      post boat_equipment_parts_path(@boat, @engine), params: { equipment_part: { part_id: parts(:oil_filter).id } }
    end
    assert_redirected_to boat_equipment_path(@boat, @engine, anchor: "spare-parts")
    assert_equal "Pièce rattachée : Filtre à huile.", flash[:notice]
  end

  test "create with a new part adds it to the common stock" do
    assert_difference -> { @engine.equipment_parts.count } => 1, -> { users(:one).parts.count } => 1 do
      post boat_equipment_parts_path(@boat, @engine),
        params: { equipment_part: { part_id: "", new_part_name: "Filtre à gasoil", new_part_unit: "piece" } }
    end
    assert users(:one).parts.find_by!(name: "Filtre à gasoil").common?
  end

  test "create with errors" do
    assert_no_difference -> { EquipmentPart.count } do
      post boat_equipment_parts_path(@boat, equipment(:impeller)), params: { equipment_part: { part_id: parts(:impeller).id } }
    end
    assert_redirected_to boat_equipment_path(@boat, equipment(:impeller), anchor: "spare-parts")
    assert_match(/déjà rattachée/, flash[:alert])
  end

  test "a part of another boat or another account is out of reach" do
    post boat_equipment_parts_path(@boat, @engine), params: { equipment_part: { part_id: parts(:shaft_anode).id } }
    assert_response :not_found

    post boat_equipment_parts_path(@boat, @engine), params: { equipment_part: { part_id: parts(:mistral_oil).id } }
    assert_response :not_found
  end

  test "destroy keeps the part in the stock" do
    assert_difference -> { EquipmentPart.count }, -1 do
      delete boat_equipment_part_path(@boat, equipment(:impeller), equipment_parts(:impeller))
    end
    assert_redirected_to boat_equipment_path(@boat, equipment(:impeller), anchor: "spare-parts")
    assert Part.exists?(parts(:impeller).id)
  end

  test "equipment of another account is out of reach" do
    post boat_equipment_parts_path(boats(:other_users_boat), equipment(:mistral_engine)),
      params: { equipment_part: { part_id: parts(:oil_filter).id } }
    assert_response :not_found

    delete boat_equipment_part_path(@boat, @engine, equipment_parts(:impeller))
    assert_response :not_found
  end
end
