# Holding or failing the fetch "Load more" makes, so a spec can see a list while its next page is in flight or after it never arrived.
module LoadMoreHelper
  # WHY: every fetch for a next page is held in the page, never answered, and counted in `window.heldPages`. It is held at the browser's network boundary because Cuprite continues an intercepted request itself; Turbo fetches through the global `fetch`, so wrapping it holds the frame's request.
  def hold_next_pages
    page.execute_script(%(window.heldPages = []; const fetch = window.fetch; window.fetch = (input, init) => String(input.url || input).includes("after=") ? new Promise(() => window.heldPages.push(input)) : fetch(input, init)))
  end

  # WHY: the first fetch for a next page fails as a dropped connection does, before any response, and every fetch after it goes through.
  def fail_the_next_page_once
    page.execute_script(%(const fetch = window.fetch; let failed = false; window.fetch = (input, init) => !failed && String(input.url || input).includes("after=") ? (failed = true, Promise.reject(new TypeError("Failed to fetch"))) : fetch(input, init)))
  end
end

RSpec.configure do |config|
  config.include LoadMoreHelper, type: :system
end
