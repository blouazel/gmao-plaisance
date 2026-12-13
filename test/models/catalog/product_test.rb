require "test_helper"

class Catalog::ProductTest < ActiveSupport::TestCase
  # The seeds update the fixtures of the same slug.
  def load_seeds = Catalog::SEEDS.glob("products/*.yml").sort.each { |path| Catalog::Product.load_file(path) }

  test "the catalog offers engines and propellers, each with plans that are valid owner plans" do
    load_seeds
    assert_operator Catalog::Product.engine.count, :>=, 15
    assert_equal %w[ Mercury Nanni Suzuki Volvo\ Penta Yamaha Yanmar ], Catalog::Product.engine.distinct.pluck(:brand).sort
    assert_equal [ "Max-Prop Boomerang", "Max-Prop Easy", "Max-Prop Whisper" ], Catalog::Product.propeller.map(&:name).sort
    Catalog::Product.includes(maintenance_plans: :plan_parts).find_each do |model|
      assert model.maintenance_plans.any?, model.name
      assert model.maintenance_plans.one?(&:wintering?), "#{model.name}: one wintering plan" if model.engine?
      assert model.propulsion.present?, model.name if model.engine?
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
    counts = -> { [ Catalog::Product.count, Catalog::MaintenancePlan.count, Catalog::PlanPart.count ] }
    before = counts.()

    load_seeds

    assert_equal before, counts.()
  end

  test "reads a quantity from the engine, puts its name in part names, leaves out what it does not give" do
    model = Catalog::Product.find_by!(slug: "yanmar-3ym30")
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

    catalog_products(:yanmar_3ym30).load_plans([ { key: "oil", title: "Vidange huile moteur", interval_hours: 150 } ])

    assert_not Catalog::MaintenancePlan.exists?(catalog_maintenance_plans(:ym_wintering).id)
    assert_nil copy.reload.catalog_maintenance_plan_id
  end

  test "name" do
    assert_equal "Volvo Penta D2-40", catalog_products(:volvo_d2_40).name
  end

  test "an engine needs its propulsion, a propeller none" do
    assert Catalog::Product.new(slug: "x", brand: "Max-Prop", model_ref: "Easy", source: "Notice", kind: :propeller).valid?
    engine = Catalog::Product.new(slug: "y", brand: "Yanmar", model_ref: "3YM30", source: "Manuel", kind: :engine)
    assert engine.invalid?
    assert_raises(ActiveRecord::StatementInvalid) { engine.save!(validate: false) }
  end

  test "matching finds a product by make and model, whatever the case and the spaces" do
    assert_equal catalog_products(:volvo_d2_40), Catalog::Product.matching(" volvo  penta ", "d2-40")
    assert_nil Catalog::Product.matching("Volvo Penta", "D2-55")
    assert_nil Catalog::Product.matching("", "D2-40")
  end
end
