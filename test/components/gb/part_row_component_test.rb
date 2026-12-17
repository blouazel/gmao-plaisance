require "test_helper"

class Gb::PartRowComponentTest < ViewComponent::TestCase
  test "a part in stock: where it is kept and how many" do
    render_inline(Gb::PartRowComponent.new(part: parts(:oil_filter)))

    assert_selector "a.gb-task.gb-part[href='/parts/#{parts(:oil_filter).id}']"
    assert_selector ".gb-task__title", text: "Filtre à huile"
    assert_selector ".gb-task__meta", text: "Stock commun · Garage · Yanmar · réf. 119305-35151"
    assert_selector ".gb-pill--neutral", text: "2 pièces"
  end

  test "below the threshold, in words as well as in color" do
    render_inline(Gb::PartRowComponent.new(part: parts(:oil), note: "Manque 2,5 L"))

    assert_selector ".gb-pill--warning", text: "Sous le seuil · 3\u00A0L"
    assert_selector ".gb-task__note", text: "Manque 2,5 L"
  end

  test "out of stock" do
    part = parts(:impeller)
    part.quantity_on_hand = 0
    render_inline(Gb::PartRowComponent.new(part: part))

    assert_selector ".gb-task__meta", text: "Alizé · À bord · réf. 1210-0001"
    assert_selector ".gb-pill--danger", text: "Épuisé · 0 pièce"
  end
end
