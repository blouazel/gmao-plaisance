import { Controller } from "@hotwired/stimulus"

// Bascule clair/sombre. Sans choix enregistré, on suit prefers-color-scheme.
export default class extends Controller {
  toggle() {
    const root = document.documentElement
    const next = root.dataset.theme === "dark" ? "light" : "dark"
    root.dataset.theme = next
    localStorage.setItem("theme", next)
  }
}
