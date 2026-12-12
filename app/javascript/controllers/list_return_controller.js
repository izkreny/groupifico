import { Controller } from "@hotwired/stimulus"

// WHY: the body is replaced on every visit and this controller with it, so what one page hands the next lives at module scope, which lasts as long as the document.
const handoff = { leaving: null, action: null, pending: null, started: false }

// WHY: a screen opened from a list remembers that list as it was left, per history entry, so the back chevron returns where Back would, through an edit and its save too; the Navigation API's entry key names the entry because it survives a reload and a later visit in the tab, where Turbo mints its `restorationIdentifier` afresh and counts its `restorationIndex` again from 0.
export default class extends Controller {
  static targets = [ "list", "back" ]

  connect() {
    if (!handoff.started) {
      handoff.started = true
      // WHY: a link opened afresh or a typed URL starts the page with nothing remembered, and Chromium keeps the entry, key included, when that URL is the one already open.
      if (performance.getEntriesByType("navigation")[0]?.type == "navigate") this.#forget()
    }
    this.#settle()
  }

  leave() {
    handoff.leaving = { list: this.hasListTarget ? location.href : null, scroll: scrollY, origin: this.#origin }
  }

  visit(event) {
    handoff.action = event.detail.action
  }

  // WHY: Turbo scrolls a page it renders to the top before it fires `turbo:load`, so the list's position goes back here rather than when the page connects.
  arrive() {
    this.#settle()

    if (handoff.pending?.list == location.href) scrollTo(0, handoff.pending.scroll)
    handoff.pending = null
  }

  back(event) {
    if (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey || event.button != 0) return

    handoff.pending = this.#origin
  }

  #settle() {
    if (handoff.action && handoff.action != "restore") {
      const origin = this.#inherit(handoff.leaving)
      origin ? this.#remember(origin) : this.#forget()
    }
    handoff.action = handoff.leaving = null

    // WHY: Turbo restores a snapshot by its URL, so a chevron another opening of the same screen pointed at its list is pointed back at the root.
    if (this.hasBackTarget) this.backTarget.href = this.#origin?.list ?? this.backTarget.dataset.listReturnRoot
  }

  // WHY: a list hands itself to the screen it opens, and that screen hands it on only to its own sub-screens, such as its edit form and the show its save redirects to.
  #inherit(leaving) {
    if (!leaving) return null

    const path = location.pathname
    const list = leaving.list && new URL(leaving.list).pathname
    if (list && path.startsWith(`${list}/`)) {
      // WHY: the record is the list's path and the next segment, so an edit opened from a row's pencil hands the list on to the show its save redirects to.
      return { list: leaving.list, scroll: leaving.scroll, record: `${list}/${path.slice(list.length + 1).split("/")[0]}` }
    }

    const record = leaving.origin?.record
    if (record && (path == record || path.startsWith(`${record}/`))) return leaving.origin

    return null
  }

  get #origin() {
    return this.#key && JSON.parse(sessionStorage.getItem(this.#key))
  }

  #remember(origin) {
    if (this.#key) sessionStorage.setItem(this.#key, JSON.stringify(origin))
  }

  #forget() {
    if (this.#key) sessionStorage.removeItem(this.#key)
  }

  // WHY: a browser without the Navigation API has no key, and its chevron keeps leading to the section's root rather than guessing at a list.
  get #key() {
    const key = globalThis.navigation?.currentEntry?.key
    return key && `list-return:${key}`
  }
}
