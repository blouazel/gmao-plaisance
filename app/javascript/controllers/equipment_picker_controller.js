import { Controller } from "@hotwired/stimulus"

// Listes en cascade pour choisir un équipement dans l'arbre d'un bateau
// (rendues par Gb::EquipmentPickerComponent). Choisir un équipement qui a des
// sous-équipements ajoute une liste « Sous-équipement » ; changer un niveau
// retire les listes en dessous. Le champ caché reçoit le dernier niveau
// choisi : une liste laissée vide garde le niveau au-dessus. Chaque choix
// émet « equipment-picker:change » avec l'id retenu.
export default class extends Controller {
  static targets = ["value", "level", "template"]
  static values = { tree: Object }

  choose(event) {
    const level = event.target.closest("[data-equipment-picker-target='level']")
    const index = this.levelTargets.indexOf(level)
    this.levelTargets.slice(index + 1).forEach((deeper) => deeper.remove())

    const chosen = event.target.value
    this.valueTarget.value = chosen || this.valueAbove(index)
    if (chosen && this.treeValue[chosen]) this.addLevel(index + 1, chosen)
    this.dispatch("change", { detail: { id: this.valueTarget.value } })
  }

  // The choice of the list above, "" at the top level.
  valueAbove(index) {
    return index > 0 ? this.levelTargets[index - 1].querySelector("select").value : ""
  }

  addLevel(index, parentId) {
    const level = this.templateTarget.content.firstElementChild.cloneNode(true)
    const select = level.querySelector("select")
    const id = select.id.replace(/_level$/, `_${index}`)
    select.id = id
    level.querySelector("label").htmlFor = id
    level.dataset.equipmentPickerTarget = "level"
    this.treeValue[parentId].forEach(([value, name]) => select.add(new Option(name, value)))
    this.templateTarget.before(level)
  }
}
