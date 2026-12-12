require "test_helper"

class Gb::StatTileComponentTest < ViewComponent::TestCase
  test "a number and a label" do
    render_inline Gb::StatTileComponent.new(count: 2, label: "En retard", tone: :danger)

    assert_selector "div.gb-stat.gb-stat--danger .gb-stat__n", text: "2"
    assert_selector ".gb-stat__l", text: "En retard"
  end

  test "as a link" do
    render_inline Gb::StatTileComponent.new(count: 0, label: "À venir", tone: :neutral, href: "#upcoming")

    assert_selector "a.gb-stat.gb-stat--neutral[href='#upcoming']"
  end

  test "refuses an unknown tone" do
    assert_raises(ArgumentError) { Gb::StatTileComponent.new(count: 1, label: "?", tone: :success) }
  end
end
