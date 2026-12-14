namespace :catalog do
  desc "Load or update the shared catalog from db/seeds/catalog"
  task load: :environment do
    Catalog.load
    puts "Catalogue : #{Catalog::BoatModel.count} gabarits, #{Catalog::EquipmentModel.count} éléments, " \
      "#{Catalog::Product.engine.count} moteurs, #{Catalog::Product.propeller.count} hélices, #{Catalog::MaintenancePlan.count} opérations d'entretien."
  end
end
