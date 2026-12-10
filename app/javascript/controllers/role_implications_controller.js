import { Controller } from "@hotwired/stimulus"

// Locks the roles a switched-on broader role already grants, per `Role#implies?`, whose answers the
// server renders onto each row: a locked switch shows on and names the role that includes it.
// WHY: a disabled switch is not posted, so each locked row keeps the member's own held state in its hidden field, which posts in its place; a save made while a role is locked never revokes it, and switching the broader role off hands each row back what it held.
export default class extends Controller {
  static targets = ["role"]

  connect() {
    this.lock()
  }

  lock() {
    const rows = this.roleTargets
    const explicit = new Map(rows.map((row) => [row, this.box(row).disabled ? this.held(row).disabled === false : this.box(row).checked]))
    const including = (row) => rows.find((other) => other !== row && explicit.get(other) && JSON.parse(other.dataset.implies).includes(this.box(row).value))

    rows.forEach((row) => {
      const box = this.box(row)
      const by = including(row)

      if (by && !box.disabled) this.held(row).disabled = !box.checked
      if (!by && box.disabled) box.checked = !this.held(row).disabled
      if (!by) this.held(row).disabled = true

      box.disabled = Boolean(by)
      if (by) box.checked = true
      row.toggleAttribute("data-implied", Boolean(by))
      row.querySelectorAll("[data-included]").forEach((note) => note.textContent = by ? `Included with ${by.querySelector("label").textContent.trim()}.` : "")
    })
  }

  // WHY: a form reset returns each switch to the state it was drawn with but leaves the locks' disabled flags behind, so every row is unlocked before the locks are drawn again.
  restart() {
    this.roleTargets.forEach((row) => {
      this.box(row).disabled = false
      this.held(row).disabled = true
    })
    this.lock()
  }

  box(row) {
    return row.querySelector("input[type=checkbox]")
  }

  held(row) {
    return row.querySelector("input[type=hidden]")
  }
}
