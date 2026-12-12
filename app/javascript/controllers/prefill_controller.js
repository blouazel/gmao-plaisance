import { Controller } from "@hotwired/stimulus"

// Propose le titre de la tâche choisie dans le champ « Opération », sans
// écraser un titre déjà saisi à la main.
//
//   <select data-action="prefill#fill"><option data-title="Vidange">…</option></select>
//   <input data-prefill-target="field">
export default class extends Controller {
  static targets = ["field"]

  connect() {
    this.proposed = this.fieldTarget.value
  }

  fill(event) {
    const option = event.target.selectedOptions[0]
    const title = option?.dataset.title || ""
    if (this.fieldTarget.value === "" || this.fieldTarget.value === this.proposed) {
      this.fieldTarget.value = title
      this.proposed = title
    }
  }
}
