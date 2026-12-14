import { Controller } from "@hotwired/stimulus"

// Bascule clair/sombre depuis l'en-tête. Connecté, le choix est enregistré
// dans les préférences du compte (url) ; sinon sur l'appareil (localStorage).
export default class extends Controller {
  static values = { url: String }

  toggle() {
    const root = document.documentElement
    const next = root.dataset.theme === "dark" ? "light" : "dark"
    root.dataset.theme = next

    if (this.urlValue) {
      root.dataset.themePreference = next
      this.save(next)
    } else {
      try { localStorage.setItem("theme", next) } catch (e) {}
    }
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
