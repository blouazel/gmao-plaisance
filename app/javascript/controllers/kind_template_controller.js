import { Controller } from "@hotwired/stimulus"

// Choisit le gabarit d'équipements qui correspond au type de bateau, sauf si
// l'utilisateur a choisi « Aucun ».
//
//   <form data-controller="kind-template">
//     <input type="radio" value="motorboat" data-action="kind-template#sync">
//     <input type="radio" data-kind-template-target="template" data-kind="motorboat">
//   </form>
export default class extends Controller {
  static targets = ["template"]

  sync(event) {
    const current = this.templateTargets.find((radio) => radio.checked)
    if (current && current.value === "") return

    const matching = this.templateTargets.find((radio) => radio.dataset.kind === event.target.value)
    if (!matching || matching.checked) return

    matching.checked = true
    matching.dispatchEvent(new Event("input", { bubbles: true }))
  }
}
