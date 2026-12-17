require "test_helper"

class Catalog::MaintenancePlanTest < ActiveSupport::TestCase
  def plan(**attributes)
    catalog_products(:yanmar_3ym30).maintenance_plans.new(key: "x", title: "Contrôle", **attributes)
  end

  test "needs months, hours or a season, and a season alone" do
    assert plan(interval_months: 12).valid?
    assert plan(interval_hours: 250, interval_months: 12).valid?
    assert plan(season: :wintering).valid?
    assert plan.invalid?
    assert plan(season: :wintering, interval_months: 12).invalid?
  end

  test "the database enforces a single trigger" do
    assert_raises(ActiveRecord::StatementInvalid) { plan.save!(validate: false) }
  end

  test "keys are unique per engine" do
    assert plan(key: "oil", interval_months: 12).invalid?
  end

  test "belongs to a product or to a template item, not both" do
    item = catalog_equipment_models(:sailboat_mainsail)
    assert item.maintenance_plans.new(key: "x", title: "Révision", interval_months: 36).valid?
    assert Catalog::MaintenancePlan.new(key: "x", title: "Révision", interval_months: 36).invalid?
    assert plan(interval_months: 36, equipment_model: item).invalid?
    assert_raises(ActiveRecord::StatementInvalid) { plan(interval_months: 36, equipment_model: item).save!(validate: false) }
  end

  test "keys are unique per template item, and may repeat across owners" do
    item = catalog_equipment_models(:sailboat_mainsail)
    item.maintenance_plans.create!(key: "oil", title: "Révision", interval_months: 36)
    assert item.maintenance_plans.new(key: "oil", title: "Révision", interval_months: 36).invalid?
  end

  test "a part counted by the piece has a whole quantity, in the model and in the database" do
    plan = catalog_products(:yanmar_3ym30).maintenance_plans.first
    filter = plan.plan_parts.new(name: "Filtre", unit: :piece, quantity: "1.5")
    assert filter.invalid?
    assert filter.errors.of_kind?(:quantity, :whole_units)
    assert_raises(ActiveRecord::StatementInvalid) { filter.save!(validate: false) }

    assert plan.plan_parts.new(name: "Huile", unit: :liter, quantity: "2.8").valid?
  end
end
