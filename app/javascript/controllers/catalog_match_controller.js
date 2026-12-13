import { Controller } from "@hotwired/stimulus"

// Suggère les marques puis les modèles du catalogue dans les champs Marque
// et Modèle (listes de suggestions, la saisie reste libre). Quand la marque
// et le modèle sont ceux d'un produit du catalogue, propose d'appliquer son
// plan d'entretien constructeur ; sinon la case est cachée et désactivée,
// donc pas envoyée.
//
//   <div data-controller="catalog-match" data-catalog-match-products-value="[…]">
//     <input data-catalog-match-target="brand" data-action="catalog-match#update">
//     <input data-catalog-match-target="model" data-action="catalog-match#update">
//     <datalist data-catalog-match-target="models"></datalist>
//     <div data-catalog-match-target="offer"><input type="checkbox"> <span data-catalog-match-target="label"></span></div>
//   </div>
export default class extends Controller {
  static targets = ["brand", "model", "models", "offer", "label", "hint"]
  static values = { products: Array, label: String, hint: String }

  connect() {
    this.update()
  }

  update() {
    const brand = this.normalize(this.brandTarget.value)
    const model = this.normalize(this.modelTarget.value)
    const ofBrand = this.productsValue.filter((product) => !brand || this.normalize(product.brand) === brand)
    this.modelsTarget.replaceChildren(...ofBrand.map((product) => new Option(product.model, product.model)))

    if (!this.hasOfferTarget) return
    const match = brand && model && ofBrand.find((product) => this.normalize(product.model) === model)
    this.offerTarget.hidden = !match
    this.offerTarget.querySelectorAll("input").forEach((input) => { input.disabled = !match })
    if (match) {
      this.labelTarget.textContent = this.labelValue.replace("%{name}", match.name)
      this.hintTarget.textContent = this.hintValue.replace("%{count}", match.plans)
    }
  }

  normalize(value) {
    return value.trim().replace(/\s+/g, " ").toLowerCase()
  }
}
