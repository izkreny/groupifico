import { Controller } from "@hotwired/stimulus"

// Locks the roles a switched-on broader role already grants, per `Role#implies?`, whose answers the
// server renders onto each row: a locked switch shows on and names the role it is already part of.
// WHY: a locked switch is disabled, so it posts nothing and a save stores the broader role alone; the switch keeps its own state in `data-held` while locked, so switching the broader role off before the save hands it back.
export default class extends Controller {
  static targets = ["role"]

  connect() {
    this.lock()
  }

  lock() {
    const rows = this.roleTargets
    const explicit = new Map(rows.map((row) => [row, this.box(row).disabled ? this.box(row).dataset.held === "true" : this.box(row).checked]))
    const including = (row) => rows.find((other) => other !== row && explicit.get(other) && JSON.parse(other.dataset.implies).includes(this.box(row).value))

    rows.forEach((row) => {
      const box = this.box(row)
      const by = including(row)

      if (by && !box.disabled) box.dataset.held = box.checked
      if (!by && box.disabled) box.checked = box.dataset.held === "true"

      box.disabled = Boolean(by)
      if (by) box.checked = true
      row.toggleAttribute("data-implied", Boolean(by))
      row.querySelectorAll("[data-included]").forEach((note) => note.textContent = by ? `Already part of the ${by.querySelector("label").textContent.trim()} role.` : "")
    })
  }

  box(row) {
    return row.querySelector("input[type=checkbox]")
  }
}
