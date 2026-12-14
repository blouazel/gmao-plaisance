import { Controller } from "@hotwired/stimulus"

// Bandeau « Hors connexion » : affiché quand l'appareil perd le réseau, ou
// quand un lien ou un formulaire n'a pas pu joindre le serveur. Rien n'est
// enregistré tant que la connexion n'est pas revenue : on le dit clairement.
export default class extends Controller {
  static targets = [ "banner" ]

  connect() {
    if (!navigator.onLine) this.offline()
  }

  // Aussi sur turbo:fetch-request-error : le serveur n'a pas répondu (réseau coupé, Pi éteint).
  offline() {
    this.bannerTarget.hidden = false
    this.element.classList.add("is-offline")
  }

  online() {
    this.bannerTarget.hidden = true
    this.element.classList.remove("is-offline")
  }

  // Une page vient de se charger : le serveur répond de nouveau.
  loaded() {
    if (navigator.onLine) this.online()
  }
}
