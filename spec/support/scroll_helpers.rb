# Where a list's scroll stands once a visit has landed on it again.
module ScrollHelpers
  # WHY: Turbo scrolls a page it renders before it fires `turbo:load`, so the drift from the held position is read there and written onto the list's new body, where a matcher can wait for it; a position that never left the top reads "unscrolled" rather than a false 0.
  def hold_scroll_on(name, list:)
    page.scroll_to settled.find_link(name), align: :center
    page.execute_script(%(const held = scrollY; addEventListener("turbo:load", () => { if (location.pathname == #{list.to_json}) document.body.dataset.scrollDrift = held > 0 ? scrollY - held : "unscrolled" })))
  end

  # Opens a row's screen from the list as it stands, its scroll held, and answers the list's URL as it was left.
  def open_from_the_list(name, list:)
    left = page.current_url
    hold_scroll_on name, list: list
    settled.click_link name
    left
  end
end

RSpec.configure do |config|
  config.include ScrollHelpers, type: :system
end
