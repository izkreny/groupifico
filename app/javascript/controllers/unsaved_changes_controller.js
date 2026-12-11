import { Controller } from "@hotwired/stimulus"

// Enables a form's save only while what it would post differs from what it held when drawn, and says which: "Save changes" or "No changes to save".
// WHY: the comparison is of the posted fields rather than of each control's look, because a locked switch shows on while its hidden field posts the member's own state, so only the fields say whether a save would change anything.
export default class extends Controller {
  static targets = ["save", "clean", "dirty"]

  connect() {
    this.saved = this.posted()
    this.compare()
  }

  compare() {
    const changed = this.posted() !== this.saved

    this.saveTarget.disabled = !changed
    this.cleanTarget.hidden = changed
    this.dirtyTarget.hidden = !changed
  }

  posted() {
    return JSON.stringify([...new FormData(this.element)].filter(([name]) => name !== "authenticity_token").map(String).sort())
  }
}
