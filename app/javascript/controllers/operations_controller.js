import { Controller } from "@hotwired/stimulus"

// Liste « Opération » d'une nouvelle intervention : ne garde que les tâches
// ouvertes de l'équipement choisi (et de ses parents), puis « Autre (non
// prévue) ». La liste est reconstruite plutôt que filtrée : Safari sur iPhone
// ignore les options cachées. Une tâche d'un équipement parent porte son nom :
// « Vidange · Moteur bâbord ». Sans tâche pour l'équipement, le champ est masqué.
//
//   <div data-controller="operations" data-action="equipment-picker:change->operations#filter">
//     <input type="hidden" name="intervention[equipment_id]">
//     <div data-operations-target="field">
//       <select data-operations-target="select">
//         <option value="12" data-title="Vidange" data-equipment="Moteur bâbord" data-equipment-ids="[4,7]">Vidange</option>
//         <option value="">Autre (non prévue)</option>
//       </select>
//     </div>
//   </div>
export default class extends Controller {
  static targets = ["field", "select"]

  connect() {
    if (!this.hasSelectTarget) return

    const options = Array.from(this.selectTarget.options)
    this.unplanned = options.find((option) => option.value === "")
    this.tasks = options.filter((option) => option.value !== "")
    this.filter()
  }

  filter(event) {
    if (!this.hasSelectTarget) return

    const equipmentId = Number(event?.detail?.id ?? this.equipmentField?.value)
    const before = this.selectTarget.value
    const tasks = this.tasks.filter((option) => equipmentId && JSON.parse(option.dataset.equipmentIds).includes(equipmentId))

    tasks.forEach((option) => {
      const own = JSON.parse(option.dataset.equipmentIds)[0] === equipmentId
      option.text = own ? option.dataset.title : `${option.dataset.title} · ${option.dataset.equipment}`
    })
    this.selectTarget.replaceChildren(...tasks, this.unplanned)
    this.selectTarget.value = tasks.some((option) => option.value === before) ? before : ""
    this.fieldTarget.hidden = tasks.length === 0

    if (this.selectTarget.value !== before) this.selectTarget.dispatchEvent(new Event("change", { bubbles: true }))
  }

  get equipmentField() {
    return this.element.querySelector("input[type=hidden][name$='[equipment_id]']")
  }
}
