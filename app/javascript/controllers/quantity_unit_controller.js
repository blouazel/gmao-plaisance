import { Controller } from "@hotwired/stimulus"

// Adapte les champs de quantité à l'unité de la pièce : une pièce se compte à
// l'unité (pas de 1, clavier numérique), un litre garde ses décimales.
// L'unité vient du premier champ actif qui la donne : une liste d'unités, ou
// une liste de pièces dont les options portent data-unit.
//
//   <div data-controller="quantity-unit">
//     <select data-quantity-unit-target="unit" data-action="quantity-unit#update">…</select>
//     <input type="number" data-quantity-unit-target="quantity" data-quantity-unit-positive="true">
//   </div>
const UNITS = ["piece", "liter"]

export default class extends Controller {
  static targets = ["unit", "quantity"]

  connect() {
    this.update()
  }

  update() {
    const piece = this.unit !== "liter"
    this.quantityTargets.forEach((field) => {
      const positive = field.dataset.quantityUnitPositive === "true"
      field.step = piece ? "1" : "0.01"
      field.min = positive ? (piece ? "1" : "0.01") : "0"
      field.inputMode = piece ? "numeric" : "decimal"
    })
  }

  get unit() {
    for (const field of this.unitTargets) {
      if (field.disabled) continue
      const option = field.selectedOptions?.[0]
      if (option?.dataset.unit) return option.dataset.unit
      if (UNITS.includes(field.value)) return field.value
    }
    return "piece"
  }
}
