require "test_helper"

class Gb::HourMeterComponentTest < ViewComponent::TestCase
  test "shows the latest reading and the record button" do
    render_inline Gb::HourMeterComponent.new(equipment: equipment(:port_engine))

    assert_selector ".gb-hours h3.gb-hours__eq", text: "Moteur bâbord · Yanmar 3YM30"
    assert_selector ".gb-hours__v", text: /\A1[[:space:]]248[[:space:]]h\z/
    assert_selector ".gb-hours__next", text: "Relevé du 15 octobre 2026"
    assert_selector "a.gb-btn--primary[aria-label='Relever les heures : Moteur bâbord']", text: "Relever les heures"
  end

  test "without a reading" do
    render_inline Gb::HourMeterComponent.new(equipment: equipment(:outboard))

    assert_selector ".gb-hours__v", text: "—"
    assert_selector ".gb-hours__next", text: "Aucun relevé pour l'instant"
  end
end
