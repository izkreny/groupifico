import { Controller } from "@hotwired/stimulus"

// WHY: Chrome on Android never sends a click after a long press: its gesture provider turns the release into a long tap and Blink dispatches contextmenu instead, so a button held for a second would submit nothing. This submits the button's form at that contextmenu, and only after a touch, so a right-click or the context-menu key keeps its menu.
export default class extends Controller {
  track(event) {
    this.touched = event.pointerType == "touch"
  }

  submit(event) {
    if (!this.touched) return

    this.touched = false
    event.preventDefault()
    this.element.form.requestSubmit(this.element)
  }
}
