require "test_helper"

class PartTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
  end

  test "needs a name, unique in its stock whatever the case" do
    assert_not @user.parts.new(name: " ").valid?

    duplicate = @user.parts.new(name: "filtre À HUILE")
    assert_not duplicate.valid?
    assert duplicate.errors.of_kind?(:name, :taken)

    assert @user.parts.new(name: "Filtre à huile", boat: boats(:alize)).valid?, "a boat's part may share a common part's name"
    assert users(:two).parts.new(name: "Filtre à huile").valid?
  end

  test "the database refuses two common parts of the same name" do
    assert_raises(ActiveRecord::RecordNotUnique) do
      Part.insert_all!([ { user_id: @user.id, name: "FILTRE à huile", unit: 0, created_at: Time.current, updated_at: Time.current } ])
    end
  end

  test "the manufacturer is optional, squished, 100 characters at most" do
    part = @user.parts.new(name: "Anode de saildrive", manufacturer: "  Tecnoseal \n ")
    assert part.valid?
    assert_equal "Tecnoseal", part.manufacturer
    assert_nil @user.parts.new(manufacturer: " ").manufacturer

    part.manufacturer = "x" * 101
    assert_not part.valid?
    assert part.errors.of_kind?(:manufacturer, :too_long)
  end

  test "the supplier link is a web address, https added when pasted without it" do
    part = @user.parts.new(name: "Anode de saildrive", supplier_url: "  www.uship.fr/anode-saildrive?ref=12  ")
    assert part.valid?
    assert_equal "https://www.uship.fr/anode-saildrive?ref=12", part.supplier_url
    assert_equal "www.uship.fr", part.supplier_host

    assert_equal "http://example.com/filtre", @user.parts.new(supplier_url: "http://example.com/filtre").supplier_url
    assert_nil @user.parts.new(supplier_url: " ").supplier_url

    [ "javascript:alert(1)", "ftp://example.com/filtre", "filtre à huile", "https://localhost" ].each do |url|
      part.supplier_url = url
      assert_not part.valid?, url
      assert part.errors.of_kind?(:supplier_url, :not_a_web_address), url
    end
  end

  test "the database accepts only web addresses as supplier links" do
    assert_raises(ActiveRecord::StatementInvalid) do
      Part.where(id: parts(:oil_filter).id).update_all("supplier_url = 'javascript:alert(1)'")
    end
  end

  test "a part belongs to a boat of its owner only" do
    part = @user.parts.new(name: "Hélice", boat: boats(:other_users_boat))

    assert_not part.valid?
    assert part.errors.of_kind?(:boat, :invalid)
  end

  test "the initial quantity is recorded as an adjustment" do
    part = @user.parts.create!(name: "Courroie d'alternateur", initial_quantity: "2")

    assert_equal 2, part.reload.quantity_on_hand
    movement = part.stock_movements.sole
    assert movement.adjustment?
    assert_equal @user.today, movement.occurred_on
  end

  test "pieces have a whole threshold and initial quantity, liters keep their decimals" do
    part = @user.parts.new(name: "Courroie", reorder_threshold: "1.5", initial_quantity: "2.5")
    assert_not part.valid?
    assert part.errors.of_kind?(:reorder_threshold, :whole_units)
    assert part.errors.of_kind?(:initial_quantity, :whole_units)

    part.unit = :liter
    assert part.valid?
  end

  test "liters become pieces only once their quantities are whole" do
    oil = parts(:oil)
    assert_not oil.update(unit: :piece), "5,5 L in the oil change plan"
    assert oil.errors.of_kind?(:unit, :fractional_quantities)

    plan_parts(:oil).update!(quantity: "5")
    oil.reload.stock_movements.create!(kind: :purchase, quantity: "0.5", occurred_on: @user.today)
    assert_not oil.reload.update(unit: :piece), "3,5 L in stock"
    assert oil.errors.of_kind?(:unit, :fractional_quantities)

    oil.reload.stock_movements.create!(kind: :purchase, quantity: "0.5", occurred_on: @user.today)
    assert oil.reload.update(unit: :piece)
  end

  test "the database keeps the stock and threshold of pieces whole" do
    assert_raises(ActiveRecord::StatementInvalid) do
      Part.transaction(requires_new: true) { parts(:oil_filter).update_column(:reorder_threshold, 1.5) }
    end
    assert_raises(ActiveRecord::StatementInvalid) do
      Part.transaction(requires_new: true) { Part.update_counters(parts(:oil_filter).id, quantity_on_hand: 0.5) }
    end
    assert_nothing_raised { Part.update_counters(parts(:oil).id, quantity_on_hand: 0.5) }
  end

  test "below threshold at or under the reorder threshold" do
    assert parts(:oil).below_threshold?
    assert_not parts(:oil_filter).below_threshold?
    assert_not parts(:impeller).below_threshold?, "no threshold, no alert"

    parts(:oil_filter).quantity_on_hand = 1
    assert parts(:oil_filter).below_threshold?
    assert_equal [ parts(:oil) ], @user.parts.below_threshold.to_a
  end

  test "usable on a boat: the common stock and that boat's parts" do
    assert_equal [ "Filtre à huile", "Huile 15W40", "Turbine Jabsco" ], @user.parts.usable_on(boats(:alize)).map(&:name)
    assert_equal [ "Anode d'arbre", "Filtre à huile", "Huile 15W40" ], @user.parts.usable_on(boats(:goeland)).map(&:name)
  end

  test "a part used by an intervention cannot be deleted" do
    assert_not parts(:oil).destroy
    assert Part.exists?(parts(:oil).id)
  end

  test "an unused part is deleted with its movements and leaves the plans" do
    part = parts(:impeller)
    maintenance_plans(:oil_change).plan_parts.create!(part: part, quantity: 1)

    assert_difference -> { StockMovement.count } => -1, -> { PlanPart.count } => -1, -> { EquipmentPart.count } => -1 do
      part.destroy!
    end
  end

  test "a part kept for the equipment of a boat cannot become another boat's own" do
    part = parts(:oil_filter)
    equipment(:port_engine).equipment_parts.create!(part: part)

    assert_not part.update(boat: boats(:goeland))
    assert part.errors.of_kind?(:boat, :used_elsewhere)
    assert part.update(boat: boats(:alize))
    assert part.update(boat: nil)
  end

  test "deleting a boat deletes its own parts" do
    assert_difference -> { Part.count }, -1 do
      boats(:goeland).destroy!
    end
  end

  test "unit price in euros" do
    part = parts(:oil_filter)
    assert_equal "18,90", part.unit_price

    part.unit_price = "abc"
    assert_not part.valid?
  end
end
