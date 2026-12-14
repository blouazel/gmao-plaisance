require "test_helper"

class Gb::EmptyStateComponentTest < ViewComponent::TestCase
  test "says what is missing, then what to do" do
    render_inline Gb::EmptyStateComponent.new(icon: :log, title: "Journal vide", action: [ "Enregistrer", "/interventions/new" ])
      .with_content("Touchez « Intervention » après chaque entretien.")

    assert_selector ".empty-state svg[aria-hidden=true]"
    assert_selector ".empty-state__title", text: "Journal vide"
    assert_selector ".empty-state__text", text: "Touchez « Intervention » après chaque entretien."
    assert_selector "a.gb-btn.gb-btn--secondary[href='/interventions/new']", text: "Enregistrer"
  end

  test "title and action are optional" do
    render_inline Gb::EmptyStateComponent.new(icon: :box).with_content("Aucune pièce.")

    assert_no_selector ".empty-state__title"
    assert_no_selector "a"
  end

  test "refuses an unknown icon" do
    assert_raises(KeyError) { Gb::EmptyStateComponent.new(icon: :kraken) }
  end
end
