# WHY: a tab shown ten rows at a time and cut at a cursor rather than an offset, as ADR 0009 decides: the cursor names the position of the last row shown, so a row that leaves the tab, answered off To do or moved to Past, shifts nothing after it. The relation arrives already ordered by `starts_at` then `id`, and `descending` says which way.
class Event::Page
  SIZE = 10
  # WHY: `starts_at` exactly as SQLite stores it, whole seconds bare and anything finer to six digits, then the `id`, so the cursor compares as the very text its row holds and never unequal to it; anything else is no cursor, and the tab starts at the top.
  CURSOR = /\A(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d(?:\.\d{1,6})?)_(\d+)\z/

  def initialize(events, after:, descending:)
    @events = events
    @descending = descending
    @starts_at, @id = CURSOR.match(after.to_s)&.captures
  end

  # What a full request for the URL shows: every row through the cursor, then the next page.
  def records
    @records ||= through_cursor + next_records
  end

  # What the next-page frame appends: the rows after the cursor, or the first page without one.
  def next_records
    @next_records ||= begin
      rows = (cursor? ? after_cursor : @events).limit(SIZE + 1).to_a
      @more = rows.size > SIZE
      rows.first(SIZE)
    end
  end

  def more?
    next_records
    @more
  end

  def next_cursor
    last = next_records.last
    "#{last.starts_at_before_type_cast}_#{last.id}" if last
  end

  private
    def cursor? = @starts_at.present?

    def through_cursor
      cursor? ? @events.where(@descending ? "(events.starts_at, events.id) >= (?, ?)" : "(events.starts_at, events.id) <= (?, ?)", @starts_at, @id.to_i).to_a : []
    end

    def after_cursor
      @events.where(@descending ? "(events.starts_at, events.id) < (?, ?)" : "(events.starts_at, events.id) > (?, ?)", @starts_at, @id.to_i)
    end
end
