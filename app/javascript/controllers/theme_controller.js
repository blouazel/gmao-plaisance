import { Controller } from "@hotwired/stimulus"

// Bascule clair/sombre. Connecté, depuis le menu du compte : le choix est
// enregistré dans les préférences du compte (url) ; déconnecté, depuis
// l'en-tête : sur l'appareil (localStorage). Un interrupteur (role="switch")
// reflète le thème affiché dans aria-checked.
export default class extends Controller {
  static values = { url: String }

  connect() {
    this.sync()
  }

  toggle() {
    const root = document.documentElement
    const next = root.dataset.theme === "dark" ? "light" : "dark"
    root.dataset.theme = next
    this.sync()

    if (this.urlValue) {
      root.dataset.themePreference = next
      this.save(next)
    } else {
      try { localStorage.setItem("theme", next) } catch (e) {}
    }
  }

  sync() {
    if (this.element.getAttribute("role") !== "switch") return
    this.element.setAttribute("aria-checked", String(document.documentElement.dataset.theme === "dark"))
  }

  save(theme) {
    const token = document.querySelector("meta[name='csrf-token']")?.content
    fetch(this.urlValue, {
      method: "PATCH",
      headers: { "Content-Type": "application/json", "Accept": "application/json", "X-CSRF-Token": token },
      body: JSON.stringify({ user: { theme } }),
      credentials: "same-origin"
    }).catch(() => {})
  }
}
