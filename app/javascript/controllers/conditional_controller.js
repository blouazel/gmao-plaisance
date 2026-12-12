import { Controller } from "@hotwired/stimulus"

// Montre ou cache des parties d'un formulaire selon la valeur d'un champ
// (liste ou boutons radio). Une partie cachée est aussi désactivée : ses
// champs ne bloquent pas l'envoi et ne sont pas envoyés.
//
//   <div data-controller="conditional">
//     <select data-conditional-target="source" data-action="conditional#update">…</select>
//     <div data-conditional-target="part" data-conditional-when="blank">…</div>
//     <div data-conditional-target="part" data-conditional-when="professional">…</div>
//   </div>
export default class extends Controller {
  static targets = ["source", "part"]

  connect() {
    this.update()
  }

  update() {
    const value = this.value
    this.partTargets.forEach((part) => {
      const when = part.dataset.conditionalWhen
      const shown = when === "blank" ? value === "" : when === "present" ? value !== "" : value === when
      part.hidden = !shown
      part.querySelectorAll("input, select, textarea").forEach((field) => { field.disabled = !shown })
    })
  }

  get value() {
    const source = this.sourceTargets.find((field) => field.type !== "radio" || field.checked)
    return source ? source.value : ""
  }
}
