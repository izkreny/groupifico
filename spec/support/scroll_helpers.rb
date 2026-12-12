# Lists to scroll, and where their scroll stands once a visit has landed on them again.
module ScrollHelpers
  # WHY: Turbo scrolls a page it renders before it fires `turbo:load`, so the drift from the held position is read there and written onto the list's new body, where a matcher can wait for it; a position that never left the top reads "unscrolled" rather than a false 0.
  def hold_scroll_on(name, list:)
    page.scroll_to find_link(name), align: :center
    page.execute_script(%(const held = scrollY; addEventListener("turbo:load", () => { if (location.pathname == #{list.to_json}) document.body.dataset.scrollDrift = held > 0 ? scrollY - held : "unscrolled" })))
  end

  # Events on fixed days ahead, named by their day, so a page's rows read in order; `asked:` puts the member's question under each.
  def upcoming_days(member, days, asked: false)
    days.map do |day|
      create(:event, group: member.group, creator: member, name: "Day #{day}", status: :confirmed, starts_at: Time.utc(2030, 1, day, 18), ends_at: Time.utc(2030, 1, day, 19)).tap do |event|
        create(:registration, event:, member:, status: :response_requested) if asked
      end
    end
  end

  # Opens a row's screen from the list as it stands, its scroll held, and answers the list's URL as it was left.
  def open_from_the_list(name, list:)
    left = page.current_url
    hold_scroll_on name, list: list
    click_link name
    left
  end
end

RSpec.configure do |config|
  config.include ScrollHelpers, type: :system
end
