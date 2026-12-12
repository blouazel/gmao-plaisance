require "test_helper"

class Gb::ButtonComponentTest < ViewComponent::TestCase
  test "renders a primary button by default" do
    render_inline(Gb::ButtonComponent.new) { "Enregistrer" }

    assert_selector "button.gb-btn.gb-btn--primary[type=button]", text: "Enregistrer"
  end

  test "renders a submit button" do
    render_inline(Gb::ButtonComponent.new(type: :submit)) { "Créer" }

    assert_selector "button[type=submit]", text: "Créer"
  end

  test "renders a link when href is given" do
    render_inline(Gb::ButtonComponent.new(variant: :secondary, href: "/boats")) { "Annuler" }

    assert_selector "a.gb-btn.gb-btn--secondary[href='/boats']", text: "Annuler"
  end

  test "fab is a primary button" do
    render_inline(Gb::ButtonComponent.new(variant: :fab, href: "/interventions/new")) { "Intervention" }

    assert_selector "a.gb-btn.gb-btn--fab.gb-btn--primary"
  end

  test "icon-only buttons keep their aria-label and extra classes" do
    render_inline(Gb::ButtonComponent.new(variant: :secondary, icon_only: true, class: "extra", aria: { label: "Changer de thème" })) { "x" }

    assert_selector "button.gb-btn--icon.extra[aria-label='Changer de thème']"
  end

  test "rejects unknown variants" do
    assert_raises(ArgumentError) { Gb::ButtonComponent.new(variant: :danger) }
  end
end
