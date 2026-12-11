import { Controller } from "@hotwired/stimulus"

// WHY: what a "Load more" link needs beyond the frame it loads into: a link has no `disabled`, so it says it is busy itself, and the link pressed goes away with the load, so focus needs somewhere to land.
export default class extends Controller {
  // WHY: `aria-disabled` rather than removing the link, so it stays focusable while the page loads, shows its spinner, and a second press starts no second load; Turbo skips a click whose default is prevented.
  hold(event) {
    const link = event.currentTarget

    if (link.getAttribute("aria-disabled") == "true") {
      event.preventDefault()
    } else {
      link.setAttribute("aria-disabled", "true")
    }
  }

  // WHY: the rows land through a stream the frame's response carries, after the frame has rendered, so focus waits for that stream's own render and then moves to the first new row's name link, the first link every row starts with.
  focus(event) {
    const stream = event.target
    if (stream.action != "append") return

    const render = event.detail.render
    event.detail.render = async (element) => {
      const [ list ] = element.targetElements
      const last = list.lastElementChild

      await render(element)

      const first = last ? last.nextElementSibling : list.firstElementChild
      first?.querySelector("a")?.focus()
    }
  }
}
