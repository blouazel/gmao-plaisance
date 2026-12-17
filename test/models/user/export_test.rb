require "test_helper"

class User::ExportTest < ActiveSupport::TestCase
  setup { travel_to Date.new(2026, 12, 12) }

  def rows(kind, user: users(:one))
    csv = User::Export.new(user, kind).to_csv
    assert csv.start_with?("﻿"), "starts with a byte order mark for Excel"
    CSV.parse(csv.delete_prefix("﻿"), col_sep: ";")
  end

  test "rejects an unknown kind" do
    assert_raises(ArgumentError) { User::Export.new(users(:one), "users") }
  end

  test "names the file after the kind and the day" do
    assert_equal "gmao-plaisance-journal-2026-12-12.csv", User::Export.new(users(:one), "interventions").filename
  end

  test "interventions: the maintenance log, newest first, in French spreadsheet format" do
    header, *lines = rows("interventions")

    assert_equal "Date", header.first
    assert_equal "Main d'œuvre (€)", header[7]
    assert_equal Intervention.where(boat: users(:one).boats).count, lines.size
    assert_equal lines.map(&:first).sort.reverse, lines.map(&:first)

    impeller = lines.find { |line| line[3] == "Remplacement de la turbine" }
    assert_equal [ "2026-06-14", "Alizé" ], impeller.first(2)
    assert_equal "Un professionnel", impeller[5]
    assert_equal "Chantier du port", impeller[6]
    assert_equal "185,00", impeller[7]
    assert_nil impeller[8]
  end

  test "interventions give the price of the equipment of a replacement" do
    Equipment::Replacement.new(equipment(:rigging), replaced_on: Date.new(2026, 12, 1), brand: "Wichard", equipment_price: "1 890").save!

    header, *lines = rows("interventions")
    assert_equal "Prix de l'équipement (€)", header[8]
    assert_equal "1890,00", lines.find { |line| line[3] == "Remplacement par Wichard" }[8]
  end

  test "interventions list the parts used and their cost" do
    line = rows("interventions").find { |row| row[0] == "2025-11-20" }

    assert_equal "Filtre à huile × 1, Huile 15W40 × 5,5", line[10]
    assert_equal "71,15", line[9] # 18,90 + 5,5 × 9,50
  end

  test "tasks: open tasks, most urgent first, with a written status" do
    header, *lines = rows("tasks")

    assert_equal "Statut", header[5]
    assert_equal users(:one).maintenance_tasks.open.count, lines.size
    statuses = lines.map { |line| line[5] }
    assert_includes statuses, "En retard"
    assert_equal "En retard", statuses.first
  end

  test "equipment: each piece after its parent" do
    _, *lines = rows("equipment")

    names = lines.map { |line| line[2] }
    impeller = lines.find { |line| line[2] == equipment(:impeller).display_name }
    assert_equal equipment(:impeller).parent.display_name, impeller[1]
    assert_operator names.index(impeller[1]), :<, names.index(impeller[2])
  end

  test "parts: quantities with decimal commas and the stock they belong to" do
    _, *lines = rows("parts")

    oil = lines.find { |line| line[0] == "Huile 15W40" }
    assert_equal [ "Huile 15W40", nil, nil, "Stock commun", "Garage", "3", "Litre", "5", "9,50" ], oil
    assert_equal "Alizé", lines.find { |line| line[0] == parts(:impeller).name }[3]
  end

  test "only exports the account's own data" do
    csv = User::Export::KINDS.map { |kind| User::Export.new(users(:one), kind).to_csv }.join
    assert_no_match(/Mistral/, csv)
  end

  test "neutralizes cells a spreadsheet would run as a formula" do
    parts(:oil_filter).update_columns(name: "=HYPERLINK(\"http://x\")", location: "-1+2")

    oil_filter = rows("parts").find { |line| line[0].include?("HYPERLINK") }
    assert_equal "'=HYPERLINK(\"http://x\")", oil_filter[0]
    assert_equal "'-1+2", oil_filter[4]
  end
end
