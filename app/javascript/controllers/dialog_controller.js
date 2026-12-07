import { Controller } from "@hotwired/stimulus"

// Opening is the only thing about the sheet that needs JavaScript: the secondary and the backdrop
// are `<form method="dialog">`, which the browser answers by closing the dialog and turbo-rails
// leaves alone, and Escape is native to `showModal()`.
export default class extends Controller {
  static targets = ["sheet", "trigger", "condition"]

  // The promise of a dialog is made here rather than in the markup, because with JavaScript off
  // there is no dialog to promise: the trigger posts the delete on the first click, and a screen
  // reader announcing a confirmation step that never arrives is worse than announcing none.
  connect() {
    this.sync()
  }

  // WHY: a trigger with a condition, such as the new event form's save with its request option, opens the sheet only while the condition is checked, so the promise follows it, on every change and on a form drawn again after a refused save with the option still picked.
  sync() {
    if (this.#armed) {
      this.triggerTarget.setAttribute("aria-haspopup", "dialog")
      this.triggerTarget.setAttribute("aria-controls", this.sheetTarget.id)
    } else {
      this.triggerTarget.removeAttribute("aria-haspopup")
      this.triggerTarget.removeAttribute("aria-controls")
    }
  }

  // The trigger is an ordinary `method: :delete` form, so with JavaScript off it submits the delete
  // straight away. The sheet's primary submits that same form, and its event bubbles back through
  // here, which is what the already-open sheet stands guard over. On an edit screen the scope also
  // holds the record's own form, whose save bubbles here too and is left alone.
  //
  // WHY: the primary closes the open sheet as it submits, because a submit that redirects back to this page is a refresh Turbo morphs, and a morph strips `open` without calling `close()`, which leaves the dialog modal and the whole page refusing clicks until a reload.
  open(event) {
    if (event.target !== this.triggerTarget.form) return
    if (this.sheetTarget.open) return this.sheetTarget.close()
    if (!this.#armed) return

    event.preventDefault()
    this.sheetTarget.showModal()
  }

  // WHY: a trigger that stands in no form, such as the members list's +, has no submit to stand guard over, so it opens its dialog directly.
  show() {
    this.sheetTarget.showModal()
  }

  // WHY: a frame inside the dialog, such as the join link's, whose response carries no matching frame - a refusal or a lapsed session redirecting elsewhere - is followed as a whole visit, so the reader lands where the redirect pointed, alert and all, instead of reading "Content missing" in the dialog.
  visit(event) {
    event.preventDefault()
    event.detail.visit(event.detail.response)
  }

  // A reader who opens the sheet and then presses Back leaves the page with `<dialog open>` in it,
  // and Turbo caches that snapshot on the way out: Forward serves it back with no request, so the
  // panel returns opened by nobody and outside the top layer, where Escape no longer dismisses it.
  close() {
    this.sheetTarget.close()
  }

  // WHY: read at the moment it is needed rather than cached, so a pick taken back just before the save is the one that counts.
  get #armed() {
    return !this.hasConditionTarget || this.conditionTarget.checked
  }
}
