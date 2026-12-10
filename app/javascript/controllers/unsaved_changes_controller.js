import { Controller } from "@hotwired/stimulus"

// Shows a form's Reset and Save only while what it would post differs from what it held when drawn.
// WHY: the comparison is of the posted fields rather than of each control's look, because a locked switch shows on while its hidden field posts the member's own state, so only the fields say whether a save would change anything.
export default class extends Controller {
  static targets = ["actions"]

  connect() {
    this.snapshot()
  }

  snapshot() {
    this.saved = this.posted()
    this.compare()
  }

  compare() {
    this.actionsTarget.hidden = this.posted() === this.saved
  }

  reset() {
    this.element.reset()
    this.dispatch("reset")
    this.compare()
  }

  posted() {
    return JSON.stringify([...new FormData(this.element)].filter(([name]) => name !== "authenticity_token").map(String).sort())
  }
}
