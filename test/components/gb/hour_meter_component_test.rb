require "test_helper"

class Gb::HourMeterComponentTest < ViewComponent::TestCase
  setup { travel_to Date.new(2026, 12, 12) }

  test "shows the latest reading and the record button" do
    render_inline Gb::HourMeterComponent.new(equipment: equipment(:starboard_engine))

    assert_selector ".gb-hours h3.gb-hours__eq", text: "Moteur tribord · Yanmar 3YM30"
    assert_selector ".gb-hours__v", text: /\A1[[:space:]]180[[:space:]]h\z/
    assert_selector ".gb-hours__read", text: "Relevé du 15 octobre 2026"
    assert_no_selector ".gb-hours__next"
    assert_selector "a.gb-btn--primary[aria-label='Relever les heures : Moteur tribord']", text: "Relever les heures"
  end

  test "shows the next hours due and the progress since the last operation" do
    task = maintenance_tasks(:oil_change)
    task.update!(due_hours: 1400, baseline_hours: 1200) # meter at 1248 h: 24 %

    render_inline Gb::HourMeterComponent.new(equipment: equipment(:port_engine))

    assert_selector ".gb-hours__next", text: /\AVidange huile moteur à 1[[:space:]]400[[:space:]]h : reste 152[[:space:]]h\z/
    assert_selector ".gb-hours__rail[role=progressbar][aria-valuenow='24']"
    assert_selector ".gb-hours__bar[style='width: 24%']"
  end

  test "an exceeded due is said in words" do
    render_inline Gb::HourMeterComponent.new(equipment: equipment(:port_engine))

    assert_selector ".gb-hours__next", text: /dépassée de 48[[:space:]]h\z/
    assert_selector ".gb-hours__rail[aria-valuenow='100']"
  end

  test "with the boat name" do
    render_inline Gb::HourMeterComponent.new(equipment: equipment(:port_engine), show_boat: true)

    assert_selector ".gb-hours__eq", text: "Alizé · Moteur bâbord · Yanmar 3YM30"
  end

  test "without a reading" do
    render_inline Gb::HourMeterComponent.new(equipment: equipment(:outboard))

    assert_selector ".gb-hours__v", text: "—"
    assert_selector ".gb-hours__read", text: "Aucun relevé pour l'instant"
  end
end
