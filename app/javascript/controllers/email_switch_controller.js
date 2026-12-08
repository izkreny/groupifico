import { Controller } from "@hotwired/stimulus"

// WHY: the request sheet's words follow its "Ask them by email" switch through one `data-email` flag the markup's group variants read, set again on connect so a page Back restores with the switch off reads as off.
export default class extends Controller {
  static targets = [ "switch" ]

  connect() {
    this.sync()
  }

  sync() {
    this.element.dataset.email = this.switchTarget.checked
  }
}
