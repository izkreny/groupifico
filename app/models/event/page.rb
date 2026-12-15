# WHY: an events tab paged by `starts_at` then `id`, so a row that leaves the tab, answered off To do or moved to Past, shifts nothing after the cursor.
class Event::Page < Page
  # WHY: `starts_at` exactly as SQLite stores it, whole seconds bare and anything finer to six digits, then the `id`, so the cursor compares as the very text its row holds and never unequal to it; anything else is no cursor, and the tab starts at the top.
  CURSOR = /\A(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d(?:\.\d{1,6})?)_(\d+)\z/

  private
    def column = "events.starts_at"

    def read_cursor(after)
      starts_at, id = CURSOR.match(after)&.captures
      [ starts_at, id.to_i ] if starts_at
    end

    def write_cursor(event) = event.starts_at_before_type_cast
end
