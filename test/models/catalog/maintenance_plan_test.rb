require "test_helper"

class Catalog::MaintenancePlanTest < ActiveSupport::TestCase
  def plan(**attributes)
    catalog_engine_models(:yanmar_3ym30).maintenance_plans.new(key: "x", title: "Contrôle", **attributes)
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
end
