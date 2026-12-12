import { Controller } from "@hotwired/stimulus"

// Arborescence à cocher. Cocher un élément coche ses parents et remet ses
// enfants à leur choix par défaut ; le décocher décoche tout ce qu'il contient.
// Les systèmes (premier niveau) se replient et affichent « cochés / total ».
//
//   <div data-controller="checklist">
//     <li data-checklist-target="node">
//       <input type="checkbox" data-action="checklist#toggle" data-preselected="true">
//       <button data-action="checklist#expand" data-checklist-target="toggle" aria-controls="…">
//         <span data-checklist-target="count"></span>
//       </button>
//       <div id="…"><ul>…</ul></div>
//     </li>
//   </div>
export default class extends Controller {
  static targets = ["node", "toggle", "count"]

  connect() {
    this.toggleTargets.forEach((button) => this.setExpanded(button, false))
    this.refresh()
  }

  toggle(event) {
    const box = event.target
    const node = box.closest("[data-checklist-target~='node']")
    if (box.checked) {
      this.descendantBoxes(node).forEach((child) => { child.checked = child.dataset.preselected === "true" })
      this.ancestorBoxes(node).forEach((parent) => { parent.checked = true })
    } else {
      this.descendantBoxes(node).forEach((child) => { child.checked = false })
    }
    this.refresh()
  }

  checkAll() {
    this.boxes.forEach((box) => { box.checked = true })
    this.refresh()
  }

  uncheckAll() {
    this.boxes.forEach((box) => { box.checked = false })
    this.refresh()
  }

  expand(event) {
    const button = event.currentTarget
    this.setExpanded(button, button.getAttribute("aria-expanded") !== "true")
  }

  setExpanded(button, expanded) {
    button.setAttribute("aria-expanded", expanded)
    document.getElementById(button.getAttribute("aria-controls")).hidden = !expanded
  }

  refresh() {
    this.countTargets.forEach((count) => {
      const boxes = this.descendantBoxes(count.closest("[data-checklist-target~='node']"))
      count.textContent = `${boxes.filter((box) => box.checked).length}/${boxes.length}`
    })
  }

  get boxes() {
    return [...this.element.querySelectorAll("input[type=checkbox]")]
  }

  ownBox(node) {
    return node.querySelector(":scope > .outfit-tree__row > input[type=checkbox]")
  }

  descendantBoxes(node) {
    return [...node.querySelectorAll("li input[type=checkbox]")].filter((box) => box !== this.ownBox(node))
  }

  ancestorBoxes(node) {
    const boxes = []
    let parent = node.parentElement.closest("[data-checklist-target~='node']")
    while (parent && this.element.contains(parent)) {
      boxes.push(this.ownBox(parent))
      parent = parent.parentElement.closest("[data-checklist-target~='node']")
    }
    return boxes
  }
}
