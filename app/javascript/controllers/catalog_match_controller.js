import { Controller } from "@hotwired/stimulus"

// Marque et modèle d'un équipement, avec le catalogue :
// - complétion en ligne : en tapant « V », la suite « olvo Penta » s'affiche
//   en gris dans le champ ; Tab, flèche droite (curseur en fin de saisie),
//   Entrée ou un toucher sur la suite l'acceptent. Le modèle se complète
//   parmi ceux de la marque saisie. La saisie reste libre ;
// - quand la marque et le modèle sont ceux d'un produit du catalogue, une
//   case propose d'appliquer son plan d'entretien constructeur ; sinon elle
//   est cachée et désactivée, donc pas envoyée.
//
//   <div data-controller="catalog-match" data-catalog-match-products-value="[…]">
//     <div class="autocomplete">
//       <input data-catalog-match-target="brand" data-action="input->catalog-match#update keydown->catalog-match#accept">
//       <div class="autocomplete__ghost"><span class="autocomplete__typed"></span><span class="autocomplete__rest" data-action="click->catalog-match#take"></span></div>
//     </div>
//     … même chose pour le modèle (target "model") …
//     <div data-catalog-match-target="offer"><input type="checkbox"> <span data-catalog-match-target="label"></span></div>
//   </div>
export default class extends Controller {
  static targets = ["brand", "model", "offer", "label", "hint"]
  static values = { products: Array, label: String, hint: String }

  connect() {
    this.update()
  }

  update() {
    this.complete(this.brandTarget, this.unique(this.productsValue.map((product) => product.brand)))
    this.complete(this.modelTarget, this.productsOfBrand.map((product) => product.model))
    this.offer()
  }

  // Tab, flèche droite en fin de saisie ou Entrée acceptent la suite proposée.
  accept(event) {
    const input = event.target
    const rest = this.restFor(input).textContent
    if (!rest) return

    const atEnd = input.selectionStart === input.value.length
    if (event.key === "Tab" || event.key === "Enter" || (event.key === "ArrowRight" && atEnd)) {
      event.preventDefault()
      this.fill(input)
    }
  }

  // Toucher la suite grise l'accepte (mobile).
  take(event) {
    const input = event.target.closest(".autocomplete").querySelector("input")
    this.fill(input)
    input.focus()
  }

  fill(input) {
    input.value = input.dataset.completion
    input.setSelectionRange(input.value.length, input.value.length)
    this.update()
  }

  complete(input, candidates) {
    const typed = input.value
    const prefix = this.normalize(typed)
    const match = prefix && candidates.find((candidate) => {
      const normalized = this.normalize(candidate)
      return normalized.startsWith(prefix) && normalized !== prefix
    })
    input.dataset.completion = match || ""
    this.typedFor(input).textContent = match ? typed : ""
    this.restFor(input).textContent = match ? match.slice(typed.length) : ""
  }

  offer() {
    if (!this.hasOfferTarget) return

    const model = this.normalize(this.modelTarget.value)
    const match = this.normalize(this.brandTarget.value) && model &&
      this.productsOfBrand.find((product) => this.normalize(product.model) === model)
    this.offerTarget.hidden = !match
    this.offerTarget.querySelectorAll("input").forEach((input) => { input.disabled = !match })
    if (match) {
      this.labelTarget.textContent = this.labelValue.replace("%{name}", match.name)
      this.hintTarget.textContent = this.hintValue.replace("%{count}", match.plans)
    }
  }

  get productsOfBrand() {
    const brand = this.normalize(this.brandTarget.value)
    return this.productsValue.filter((product) => !brand || this.normalize(product.brand) === brand)
  }

  typedFor(input) {
    return input.closest(".autocomplete").querySelector(".autocomplete__typed")
  }

  restFor(input) {
    return input.closest(".autocomplete").querySelector(".autocomplete__rest")
  }

  unique(values) {
    return [ ...new Set(values) ]
  }

  normalize(value) {
    return value.trim().replace(/\s+/g, " ").toLowerCase()
  }
}
