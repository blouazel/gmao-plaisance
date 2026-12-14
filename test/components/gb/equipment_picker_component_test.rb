require "test_helper"

class Gb::EquipmentPickerComponentTest < ViewComponent::TestCase
  test "without a choice, only the top level is listed" do
    render_picker(nil)

    assert_selector "input[type=hidden][name='maintenance_task[equipment_id]']:not([value])", visible: false
    assert_selector ".field", count: 1
    assert_selector "label[for=maintenance_task_equipment_id]", text: "Équipement"
    assert_selector "select#maintenance_task_equipment_id[required]:not([name])"
    assert_equal [ "", "Propulsion", "Gréement" ], page.all("#maintenance_task_equipment_id option").map(&:text)
  end

  test "a chosen item shows the lists down to it" do
    render_picker(equipment(:impeller))

    assert_selector "input[type=hidden][value='#{equipment(:impeller).id}']", visible: false
    assert_selector "#maintenance_task_equipment_id option[selected]", text: "Propulsion"
    assert_selector "label[for=maintenance_task_equipment_id_1]", text: "Sous-équipement"
    assert_selector "#maintenance_task_equipment_id_1:not([required]) option[selected]", text: "Moteur bâbord"
    assert_selector "#maintenance_task_equipment_id_2 option[selected]", text: "Turbine"
    assert_selector ".field", count: 3 # the impeller has no sub-equipment
  end

  test "a chosen intermediate item opens its sub-equipment list, left blank" do
    render_picker(equipment(:port_engine))

    assert_selector ".field", count: 3
    assert_equal [ "Aucun en particulier", "Turbine" ], page.all("#maintenance_task_equipment_id_2 option").map(&:text)
    assert_no_selector "#maintenance_task_equipment_id_2 option[selected]"
  end

  test "the tree of children is given to the controller" do
    render_picker(nil)

    tree = JSON.parse(page.find(".gb-cascade")["data-equipment-picker-tree-value"])
    assert_equal [ [ equipment(:port_engine).id, "Moteur bâbord" ], [ equipment(:starboard_engine).id, "Moteur tribord" ] ],
      tree[equipment(:propulsion).id.to_s]
    assert_equal [ [ equipment(:impeller).id, "Turbine" ] ], tree[equipment(:port_engine).id.to_s]
    template = rendered_content[%r{<template data-equipment-picker-target="template">(.*)</template>}m, 1]
    assert_equal [ "Aucun en particulier" ], template.scan(%r{<option[^>]*>([^<]*)</option>}).flatten # the controller adds the children
  end

  private
    def render_picker(chosen)
      boat = boats(:alize)
      task = boat.maintenance_tasks.corrective.new(equipment: chosen)
      form = ActionView::Helpers::FormBuilder.new(:maintenance_task, task, vc_test_controller.view_context, {})
      render_inline Gb::EquipmentPickerComponent.new(form: form, equipment: boat.equipment)
    end
end
