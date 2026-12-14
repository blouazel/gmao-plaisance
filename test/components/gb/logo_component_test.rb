require "test_helper"

class Gb::LogoComponentTest < ViewComponent::TestCase
  test "decorative by default, at the requested size" do
    render_inline Gb::LogoComponent.new(size: 28)

    assert_selector "svg.gb-logo[width='28'][height='28'][aria-hidden='true']", visible: :all
    assert_no_selector "svg.gb-logo[role='img']", visible: :all
  end

  test "labelled when standing alone" do
    render_inline Gb::LogoComponent.new(label: "GMAO Plaisance")

    assert_selector "svg.gb-logo[role='img'] title", text: "GMAO Plaisance", visible: :all
  end

  test "each instance points to its own mask" do
    render_inline Gb::LogoComponent.new
    mask_id = page.find("mask", visible: :all)[:id]

    assert_selector "g[mask='url(##{mask_id})']", visible: :all
  end
end
