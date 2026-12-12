require "test_helper"

class Gb::TaskRowComponentTest < ViewComponent::TestCase
  setup { travel_to Date.new(2026, 12, 12) }

  test "title, context and status, the whole row links to the task" do
    task = maintenance_tasks(:oil_change)
    render_inline Gb::TaskRowComponent.new(task: task)

    assert_selector "a.gb-task[href='/boats/#{task.boat_id}/maintenance_tasks/#{task.id}']"
    assert_selector ".gb-task__title", text: "Vidange huile moteur"
    assert_selector ".gb-task__meta", text: "Moteur bâbord · tous les 12 mois ou 200 h"
    assert_selector ".gb-pill--danger", text: "En retard · 22 j"
  end

  test "context of other plans" do
    render_inline Gb::TaskRowComponent.new(task: maintenance_tasks(:rigging_check), show_boat: true)
    assert_selector ".gb-task__meta", text: "Alizé · Gréement · tous les 12 mois"

    render_inline Gb::TaskRowComponent.new(task: maintenance_tasks(:wintering))
    assert_selector ".gb-task__meta", text: "Moteur bâbord · à l'hivernage"

    render_inline Gb::TaskRowComponent.new(task: maintenance_tasks(:mistral_oil_change))
    assert_selector ".gb-task__meta", text: "Moteur · tous les 100 h"
  end
end
