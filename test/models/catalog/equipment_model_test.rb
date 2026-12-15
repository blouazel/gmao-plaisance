require "test_helper"

class Catalog::EquipmentModelTest < ActiveSupport::TestCase
  test "a system needs a category" do
    item = catalog_boat_models(:sailboat).equipment_models.new(key: "misc", name: "Divers")
    assert item.invalid?
    assert item.errors.of_kind?(:category, :blank)
  end

  test "keys are unique within a template" do
    item = catalog_boat_models(:sailboat).equipment_models.new(key: "engine", name: "Moteur", parent: catalog_equipment_models(:sailboat_propulsion))
    assert item.invalid?
    assert item.errors.of_kind?(:key, :taken)
    assert catalog_boat_models(:motorboat).equipment_models.new(key: "spinnaker", name: "Spi", category: "sails").valid?
  end

  test "the parent belongs to the same template" do
    item = catalog_boat_models(:motorboat).equipment_models.new(key: "x", name: "X", parent: catalog_equipment_models(:sailboat_propulsion))
    assert item.invalid?
    assert item.errors.of_kind?(:parent, :invalid)
  end

  SERVICE = { key: "service", title: "Révision du radeau de survie", interval_months: 36 }.freeze

  def liferaft_model
    catalog_equipment_models(:sailboat_mainsail).update!(key: "liferaft", name: "Radeau de survie")
    catalog_equipment_models(:sailboat_mainsail)
  end

  def liferaft_on(boat, **attributes)
    boat.equipment.create!(name: "Radeau de survie", catalog_equipment_model: liferaft_model, **attributes)
  end

  test "a plan new to the template reaches the equipment already copied from the item" do
    travel_to Date.new(2026, 12, 15) do
      fitted = liferaft_on(boats(:alize), installed_on: Date.new(2025, 4, 1))
      unfitted = liferaft_on(boats(:alize))
      by_hand = boats(:alize).equipment.create!(name: "Radeau de survie")

      liferaft_model.load_plans([ SERVICE ])

      [ [ fitted, Date.new(2028, 4, 1) ], [ unfitted, Date.new(2029, 12, 15) ] ].each do |equipment, due_on|
        plan = equipment.maintenance_plans.sole
        assert_equal [ "Révision du radeau de survie", 36 ], [ plan.title, plan.interval_months ]
        assert_equal liferaft_model.maintenance_plans.sole, plan.catalog_maintenance_plan
        assert_equal due_on, plan.open_task.due_on
      end
      assert_empty by_hand.maintenance_plans
    end
  end

  test "loading again copies nothing more and does not bring back a copy the owner deleted" do
    kept = liferaft_on(boats(:alize))
    deleted = liferaft_on(boats(:alize))
    liferaft_model.load_plans([ SERVICE ])
    deleted.maintenance_plans.sole.destroy!

    assert_no_difference -> { MaintenancePlan.count } do
      liferaft_model.load_plans([ SERVICE.merge(title: "Révision du radeau") ])
    end
    assert_equal "Révision du radeau", liferaft_model.maintenance_plans.sole.title
    assert_equal "Révision du radeau de survie", kept.maintenance_plans.sole.title
  end
end
