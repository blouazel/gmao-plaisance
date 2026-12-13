require "test_helper"

class Catalog::EngineModelTest < ActiveSupport::TestCase
  # The seeds update the fixtures of the same slug.
  def load_seeds = Catalog::SEEDS.glob("engine_models/*.yml").sort.each { |path| Catalog::EngineModel.load_file(path) }

  test "the catalog offers at least 15 engines, each with plans that are valid owner plans" do
    load_seeds
    assert_operator Catalog::EngineModel.count, :>=, 15
    assert_equal %w[ Mercury Nanni Suzuki Volvo\ Penta Yamaha Yanmar ], Catalog::EngineModel.distinct.pluck(:brand).sort
    Catalog::EngineModel.includes(maintenance_plans: :plan_parts).find_each do |model|
      assert model.maintenance_plans.any?, model.name
      assert model.maintenance_plans.one?(&:wintering?), "#{model.name}: one wintering plan"
      model.maintenance_plans.each do |plan|
        assert plan.valid?, "#{model.name}, #{plan.title}: #{plan.errors.full_messages}"
        plan.plan_parts.each do |part|
          assert part.valid?, "#{model.name}, #{part.name}"
          assert_no_match "%{", part.name
        end
      end
    end
  end

  test "loading is replayable" do
    load_seeds
    counts = -> { [ Catalog::EngineModel.count, Catalog::MaintenancePlan.count, Catalog::PlanPart.count ] }
    before = counts.()

    load_seeds

    assert_equal before, counts.()
  end

  test "reads a quantity from the engine, puts its name in part names, leaves out what it does not give" do
    model = Catalog::EngineModel.find_by!(slug: "yanmar-3ym30")
    model.load_plans([
      { key: "oil", title: "Vidange %{model}", interval_months: 12, parts: [
        { name: "Huile", unit: "liter", quantity: "oil_capacity_liters" },
        { name: "Bougie %{model}", quantity: "spark_plugs" },
        { name: "Turbine %{model}", quantity: 1 }
      ] }
    ], quantities: { oil_capacity_liters: 2.8 })

    plan = model.maintenance_plans.reload.sole
    assert_equal "Vidange Yanmar 3YM30", plan.title
    assert_equal [ [ "Huile", "liter", 2.8 ], [ "Turbine Yanmar 3YM30", "piece", 1 ] ],
      plan.plan_parts.map { [ it.name, it.unit, it.quantity ] }
  end

  test "a plan no longer listed is removed, its copies keep going without their catalog link" do
    copy = equipment(:port_engine).maintenance_plans.create!(title: "Vidange", interval_months: 12,
      catalog_maintenance_plan: catalog_maintenance_plans(:ym_wintering))

    catalog_engine_models(:yanmar_3ym30).load_plans([ { key: "oil", title: "Vidange huile moteur", interval_hours: 150 } ])

    assert_not Catalog::MaintenancePlan.exists?(catalog_maintenance_plans(:ym_wintering).id)
    assert_nil copy.reload.catalog_maintenance_plan_id
  end

  test "name" do
    assert_equal "Volvo Penta D2-40", catalog_engine_models(:volvo_d2_40).name
  end
end
