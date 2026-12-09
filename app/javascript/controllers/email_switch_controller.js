import { Controller } from "@hotwired/stimulus"

// WHY: the request sheet's words follow its "Ask them by email" switch through one `data-email` flag the markup's group variants read; the server draws it matching the switch, and Turbo's snapshot keeps both as the switch last left them.
export default class extends Controller {
  static targets = [ "switch" ]

  sync() {
    this.element.dataset.email = this.switchTarget.checked
  }
}
