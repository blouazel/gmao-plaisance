# Shared reference data (boat templates, engines and propellers with their maintenance plans),
# loaded from db/seeds/catalog/*.yml. An owner never edits it: what they pick
# is copied into their own records, which keep a catalog_*_id for traceability.
module Catalog
  def self.table_name_prefix = "catalog_"

  SEEDS = Rails.root.join("db/seeds/catalog")

  def self.load
    SEEDS.glob("boat_models/*.yml").sort.each { |path| BoatModel.load_file(path) }
    SEEDS.glob("products/*.yml").sort.each { |path| Product.load_file(path) }
  end
end
