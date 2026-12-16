require "test_helper"

class Catalog::BoatModelTest < ActiveSupport::TestCase
  test "preselected ids leave out unchecked items and everything under them" do
    model = catalog_boat_models(:sailboat)
    catalog_equipment_models(:sailboat_engine).update!(preselected: false)

    assert_equal %i[sailboat_propulsion sailboat_propeller sailboat_sails sailboat_mainsail].map { |name| catalog_equipment_models(name).id },
      model.preselected_ids
  end

  test "the shipped templates load, and loading again changes nothing" do
    Catalog.load
    sailboat = Catalog::BoatModel.find_by!(slug: "sailboat")
    motorboat = Catalog::BoatModel.find_by!(slug: "motorboat")
    counts = [ sailboat, motorboat ].map { |model| model.equipment_models.count }

    assert_no_difference -> { Catalog::EquipmentModel.count } do
      Catalog.load
    end
    assert_equal counts, [ sailboat, motorboat ].map { |model| model.reload.equipment_models.count }

    assert sailboat.sailboat?
    assert motorboat.motorboat?
    assert_equal Equipment.categories.keys, sailboat.equipment_models.where(parent_id: nil).map(&:category)
    engine = sailboat.equipment_models.find_by!(key: "engine")
    assert engine.per_engine?
    assert engine.tracks_hours?
    assert_includes engine.children.map(&:name), "Circuit de refroidissement"
  end

  test "every template plans the life raft's service every three years" do
    Catalog.load
    counts = -> { [ Catalog::MaintenancePlan.count, MaintenancePlan.count ] }
    before = counts.()

    Catalog.load

    assert_equal before, counts.()
    %w[sailboat motorboat].each do |slug|
      liferaft = Catalog::BoatModel.find_by!(slug: slug).equipment_models.find_by!(key: "liferaft")
      plan = liferaft.maintenance_plans.sole
      assert_equal [ "Révision du radeau de survie", 36, nil ], [ plan.title, plan.interval_months, plan.season ], slug
      assert plan.valid?, slug
    end
  end

  test "the hull and deck are split into underwater hull, topsides and deck" do
    Catalog.load

    { "sailboat" => [ [ "Carène", "Quille", "Vannes", "Passe-coques" ],
        [ "Hublots", "Panneaux de pont", "Chandeliers et filières", "Balcons", "Bimini", "Capote de descente" ] ],
      "motorboat" => [ [ "Carène", "Vannes", "Passe-coques", "Flaps" ],
        [ "Hublots", "Panneaux de pont", "Balcons et mains courantes", "Taquets", "Taud et bimini" ] ] }.each do |slug, (below, on_deck)|
      model = Catalog::BoatModel.find_by!(slug: slug)
      hull = model.equipment_models.find_by!(key: "hull_and_deck")
      assert_equal [ "Œuvres vives", "Œuvres mortes", "Pont" ], hull.children.map(&:name), slug
      assert_equal below, model.equipment_models.find_by!(key: "underwater_hull").children.map(&:name), slug
      assert_equal on_deck, model.equipment_models.find_by!(key: "deck").children.map(&:name), slug
    end
  end

  test "the sailboat keeps its lines in the running rigging and its deck gear in the deck hardware" do
    Catalog.load
    model = Catalog::BoatModel.find_by!(slug: "sailboat")
    children = ->(key) { model.equipment_models.find_by!(key: key).children.map(&:name) }

    assert_equal [ "Gréement dormant", "Gréement courant", "Accastillage", "Voiles" ],
      model.equipment_models.where(parent_id: nil).map(&:name)[1, 4]
    assert_equal [ "Bôme", "Drisses et balancines", "Écoutes", "Bosses de ris", "Hale-bas", "Lazy-bag et lazy-jacks" ],
      children.("running_rigging")
    assert_equal [ "Winchs", "Bloqueurs", "Poulies et renvois", "Taquets", "Rails et chariots de génois",
      "Rail d'écoute de grand-voile", "Enrouleur de génois" ], children.("deck_hardware")
    assert_equal "deck_hardware", model.equipment_models.find_by!(key: "deck_hardware").category
  end

  test "loading updates items by key and removes the ones no longer listed" do
    model = catalog_boat_models(:sailboat)
    copied = users(:one).boats.create!(name: "Kraken", kind: :sailboat).equipment.create!(
      name: "Spinnaker", catalog_equipment_model: catalog_equipment_models(:sailboat_spinnaker))
    file = Tempfile.new([ "sailboat", ".yml" ])
    file.write({ "slug" => "sailboat", "name" => "Voilier de croisière", "kind" => "sailboat", "equipment" => [
      { "key" => "sails", "name" => "Voiles", "category" => "sails", "children" => [ { "key" => "mainsail", "name" => "GV" } ] }
    ] }.to_yaml)
    file.close

    Catalog::BoatModel.load_file(file.path)

    assert_equal "Voilier de croisière", model.reload.name
    assert_equal [ [ "mainsail", "sails", "GV" ], [ "sails", nil, "Voiles" ] ],
      model.equipment_models.map { |item| [ item.key, item.parent&.key, item.name ] }.sort_by(&:first)
    assert_equal catalog_equipment_models(:sailboat_mainsail).id, model.equipment_models.find_by!(key: "mainsail").id
    assert_nil copied.reload.catalog_equipment_model_id
  ensure
    file&.unlink
  end
end
