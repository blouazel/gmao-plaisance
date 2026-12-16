import { Controller } from "@hotwired/stimulus"

// Colonne latérale des équipements : quand l'arborescence est plus haute que
// l'écran, la fait défiler jusqu'à l'équipement affiché, sans bouger la page.
// Les branches se déplient et se replient d'un bouton.
export default class extends Controller {
  connect() {
    const current = this.element.querySelector(".tree [aria-current='page']")
    if (!current || this.element.scrollHeight <= this.element.clientHeight) return

    const top = current.getBoundingClientRect().top - this.element.getBoundingClientRect().top + this.element.scrollTop
    this.element.scrollTop = top - (this.element.clientHeight - current.offsetHeight) / 2
  }

  // Déplie ou replie les sous-équipements d'une branche.
  toggle({ currentTarget: button }) {
    const expanded = button.getAttribute("aria-expanded") === "true"
    button.setAttribute("aria-expanded", String(!expanded))
    document.getElementById(button.getAttribute("aria-controls")).hidden = expanded
  }
}
