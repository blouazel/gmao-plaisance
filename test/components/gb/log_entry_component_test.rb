require "test_helper"

class Gb::LogEntryComponentTest < ViewComponent::TestCase
  test "date, title, context and cost, the whole row links to the intervention" do
    intervention = interventions(:impeller_replacement)
    render_inline Gb::LogEntryComponent.new(intervention: intervention)

    assert_selector "a.gb-entry[href='/boats/#{intervention.boat_id}/interventions/#{intervention.id}']"
    assert_selector ".gb-entry__day", text: "14"
    assert_selector ".gb-entry__month", text: "juin"
    assert_selector ".visually-hidden", text: "14 juin 2026"
    assert_selector ".gb-entry__title", text: "Remplacement de la turbine"
    assert_selector ".gb-entry__meta", text: "Turbine · Chantier du port (professionnel)"
    assert_selector ".gb-entry__cost", text: "185,00 €"
  end

  test "no cost when there was none, equipment left out on its own history" do
    render_inline Gb::LogEntryComponent.new(intervention: interventions(:oil_change_last_year), show_equipment: false)

    assert_selector ".gb-entry__meta", text: /\AMoi\z/
    assert_no_selector ".gb-entry__cost"
  end
end
