require "test_helper"

class Gb::StatusPillComponentTest < ViewComponent::TestCase
  setup { travel_to Date.new(2026, 12, 12) }

  def pill_for(task)
    render_inline Gb::StatusPillComponent.for_task(task)
  end

  test "maps a status to its tone" do
    render_inline Gb::StatusPillComponent.new(status: "overdue", label: "En retard · 6 j")

    assert_selector "span.gb-pill.gb-pill--danger", text: "En retard · 6 j"
  end

  test "overdue by date or by hours" do
    pill_for(maintenance_tasks(:oil_change)) # 22 days and 48 h late: the date is shown
    assert_selector ".gb-pill--danger", text: "En retard · 22 j"

    pill_for(maintenance_tasks(:mistral_oil_change))
    assert_selector ".gb-pill--danger", text: /\AEn retard · 50[[:space:]]h\z/
  end

  test "due soon" do
    pill_for(maintenance_tasks(:rigging_check))
    assert_selector ".gb-pill--warning", text: "Dans 20 j"

    pill_for(maintenance_tasks(:rigging_check).tap { |task| task.due_on = Date.new(2026, 12, 12) })
    assert_selector ".gb-pill--warning", text: "Aujourd'hui"

    pill_for(maintenance_tasks(:rigging_check).tap { |task| task.due_on = Date.new(2026, 12, 13) })
    assert_selector ".gb-pill--warning", text: "Demain"

    pill_for(maintenance_tasks(:mistral_oil_change).tap { |task| task.due_hours = 305 })
    assert_selector ".gb-pill--warning", text: /\ADans 5[[:space:]]h\z/
  end

  test "upcoming shows the date, with the year when it is not this year" do
    pill_for(maintenance_tasks(:wintering))
    assert_selector ".gb-pill--neutral", text: "15 octobre 2027"

    pill_for(maintenance_tasks(:wintering).tap { |task| task.due_on = Date.new(2026, 12, 25) + 30 })
    assert_selector ".gb-pill--neutral", text: "24 janvier 2027"

    travel_to Date.new(2027, 1, 2)
    pill_for(maintenance_tasks(:wintering).reload)
    assert_selector ".gb-pill--neutral", text: "15 octobre"
  end

  test "upcoming by hours" do
    pill_for(maintenance_tasks(:mistral_oil_change).tap { |task| task.due_hours = 400 })
    assert_selector ".gb-pill--neutral", text: /\AÀ 400[[:space:]]h\z/
  end

  test "closed tasks" do
    pill_for(maintenance_tasks(:oil_change_last_year))
    assert_selector ".gb-pill--success", text: "Fait"
  end
end
