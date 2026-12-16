require "test_helper"

class MaintenancePlansHelperTest < ActionView::TestCase
  include ApplicationHelper

  test "frequency in months, in years from two whole years on, or a season" do
    assert_equal "tous les mois", plan_frequency(MaintenancePlan.new(interval_months: 1))
    assert_equal "tous les 12 mois ou #{format_hours(200)}", plan_frequency(MaintenancePlan.new(interval_months: 12, interval_hours: 200))
    assert_equal "tous les 18 mois", plan_frequency(MaintenancePlan.new(interval_months: 18))
    assert_equal "tous les 3 ans", plan_frequency(MaintenancePlan.new(interval_months: 36))
    assert_equal "à l'hivernage", plan_frequency(MaintenancePlan.new(season: :wintering))
  end
end
