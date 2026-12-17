require "test_helper"

class EquipmentPartTest < ActiveSupport::TestCase
  setup do
    @engine = equipment(:port_engine)
  end

  test "needs a part" do
    link = @engine.equipment_parts.new

    assert_not link.valid?
    assert link.errors.added?(:part, :blank)
  end

  test "a part is attached once to an equipment" do
    link = equipment(:impeller).equipment_parts.new(part: parts(:impeller))

    assert_not link.valid?
    assert link.errors.of_kind?(:part_id, :taken)
    assert_raises(ActiveRecord::RecordNotUnique) { link.save(validate: false) }
  end

  test "a part fits several equipment" do
    assert_difference -> { parts(:oil_filter).equipment.count }, 2 do
      @engine.equipment_parts.create!(part: parts(:oil_filter))
      equipment(:starboard_engine).equipment_parts.create!(part: parts(:oil_filter))
    end
  end

  test "the part must be usable on the boat" do
    assert_not @engine.equipment_parts.new(part: parts(:shaft_anode)).valid?
    assert_not @engine.equipment_parts.new(part: parts(:mistral_oil)).valid?
    assert equipment(:outboard).equipment_parts.new(part: parts(:shaft_anode)).valid?
  end

  test "a new part is created in the common stock" do
    assert_difference -> { users(:one).parts.count } do
      @engine.equipment_parts.create!(new_part_name: "  Filtre à  gasoil ", new_part_unit: "piece")
    end

    part = users(:one).parts.find_by!(name: "Filtre à gasoil")
    assert part.common?
    assert_equal [ @engine ], part.equipment
  end

  test "a new part with the name of an existing one reuses it" do
    link = @engine.equipment_parts.create!(new_part_name: "filtre à HUILE")

    assert_equal parts(:oil_filter), link.part
  end

  test "detaching keeps the part in the stock" do
    equipment_parts(:impeller).destroy!

    assert Part.exists?(parts(:impeller).id)
  end

  test "deleting the equipment keeps the part in the stock" do
    assert_difference -> { EquipmentPart.count }, -1 do
      equipment(:port_engine).destroy!
    end
    assert Part.exists?(parts(:impeller).id)
  end
end
