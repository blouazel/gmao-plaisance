require "test_helper"

class Parts::StockMovementsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    travel_to Date.new(2026, 12, 12)
    @part = parts(:oil)
  end

  test "new purchase" do
    get new_part_stock_movement_path(@part, kind: :purchase)

    assert_response :success
    assert_select "h1", "Entrée de stock"
    assert_select "label", "Quantité reçue (litre)"
    assert_select "input[name='stock_movement[occurred_on]'][value='2026-12-12']"
    assert_select "input[name='stock_movement[quantity]'][step='0.01'][min='0.01'][inputmode=decimal]"
  end

  test "pieces are counted by whole units" do
    get new_part_stock_movement_path(parts(:oil_filter), kind: :adjustment)
    assert_select "input[name='stock_movement[counted_quantity]'][step='1'][min='0'][inputmode=numeric]"

    assert_no_difference -> { StockMovement.count } do
      post part_stock_movements_path(parts(:oil_filter)), params: { stock_movement: { kind: "purchase", quantity: "1.5", occurred_on: "2026-12-10" } }
    end
    assert_response :unprocessable_entity
    assert_select ".form-errors", /nombre entier/
  end

  test "a purchase adds to the stock" do
    post part_stock_movements_path(@part), params: { stock_movement: { kind: "purchase", quantity: "5", occurred_on: "2026-12-10" } }

    assert_redirected_to part_path(@part)
    assert_equal 8, @part.reload.quantity_on_hand
    assert_equal "Entrée enregistrée : 5 L.", flash[:notice]
  end

  test "an inventory records the difference" do
    post part_stock_movements_path(@part), params: { stock_movement: { kind: "adjustment", counted_quantity: "2.5", occurred_on: "2026-12-12" } }

    assert_equal BigDecimal("2.5"), @part.reload.quantity_on_hand
    assert_equal BigDecimal("-0.5"), @part.stock_movements.first.quantity
  end

  test "errors" do
    post part_stock_movements_path(@part), params: { stock_movement: { kind: "adjustment", counted_quantity: "3", occurred_on: "2026-12-12" } }

    assert_response :unprocessable_entity
    assert_select ".form-errors", /rien à ajuster/
  end

  test "a consumption cannot be entered here" do
    post part_stock_movements_path(@part), params: { stock_movement: { kind: "consumption", quantity: "1", occurred_on: "2026-12-12" } }

    assert @part.stock_movements.first.purchase?
  end

  test "destroy a purchase corrects the stock, a consumption stays with its intervention" do
    delete part_stock_movement_path(@part, stock_movements(:oil_purchase))
    assert_equal BigDecimal("-5.5"), @part.reload.quantity_on_hand

    delete part_stock_movement_path(@part, stock_movements(:oil_used))
    assert_response :not_found
  end

  test "parts of another account are out of reach" do
    post part_stock_movements_path(parts(:mistral_oil)), params: { stock_movement: { kind: "purchase", quantity: "5", occurred_on: "2026-12-10" } }
    assert_response :not_found
  end
end
