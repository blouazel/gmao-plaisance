import { Controller } from "@hotwired/stimulus"

// Poignée de la colonne des équipements : cliquer-glisser pour l'élargir ou
// la réduire, flèches gauche/droite au clavier (Début/Fin pour les bornes),
// double-clic pour revenir à la largeur par défaut. La largeur est retenue
// sur l'appareil (localStorage) et reposée avant le premier rendu (layout).
const STORAGE_KEY = "sidebarWidth"
const STEP = 16

export default class extends Controller {
  static values = { min: Number, max: Number, default: Number }

  connect() {
    this.update(this.currentWidth())
  }

  start(event) {
    if (event.button !== 0) return
    event.preventDefault()
    this.element.setPointerCapture(event.pointerId)
    this.element.classList.add("is-resizing")
    document.documentElement.classList.add("is-resizing-sidebar")
    const left = this.sidebar.getBoundingClientRect().left
    const move = (moveEvent) => this.resize(moveEvent.clientX - left)
    const stop = () => {
      this.element.removeEventListener("pointermove", move)
      this.element.removeEventListener("pointerup", stop)
      this.element.removeEventListener("pointercancel", stop)
      this.element.classList.remove("is-resizing")
      document.documentElement.classList.remove("is-resizing-sidebar")
      this.save()
    }
    this.element.addEventListener("pointermove", move)
    this.element.addEventListener("pointerup", stop)
    this.element.addEventListener("pointercancel", stop)
  }

  key(event) {
    const width = this.currentWidth()
    const next = { ArrowLeft: width - STEP, ArrowRight: width + STEP, Home: this.minValue, End: this.maxValue }[event.key]
    if (next === undefined) return
    event.preventDefault()
    this.resize(next)
    this.save()
  }

  reset() {
    document.documentElement.style.removeProperty("--sidebar-width")
    try { localStorage.removeItem(STORAGE_KEY) } catch (e) {}
    this.update(this.defaultValue)
  }

  resize(width) {
    const clamped = Math.round(Math.min(this.maxValue, Math.max(this.minValue, width)))
    document.documentElement.style.setProperty("--sidebar-width", `${clamped}px`)
    this.update(clamped)
  }

  save() {
    try { localStorage.setItem(STORAGE_KEY, String(this.currentWidth())) } catch (e) {}
  }

  update(width) {
    this.element.setAttribute("aria-valuenow", String(width))
  }

  currentWidth() {
    const width = parseInt(document.documentElement.style.getPropertyValue("--sidebar-width"), 10)
    return Number.isNaN(width) ? this.defaultValue : width
  }

  get sidebar() {
    return document.getElementById(this.element.getAttribute("aria-controls"))
  }
}
