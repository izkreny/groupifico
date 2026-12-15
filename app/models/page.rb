# WHY: a list shown ten rows at a time and cut at a cursor rather than an offset, as ADR 0009 decides: the cursor names the position of the last row shown, so a row that leaves the list shifts nothing after it. The relation arrives already ordered by the subclass's column then `id`, and `descending` says which way. Each subclass names that column and writes and reads its own cursor, since what a sort value looks like in a URL is the list's own business.
class Page
  SIZE = 10

  def initialize(rows, after:, descending: false)
    @rows = rows
    @descending = descending
    @key, @id = read_cursor(after.to_s)
  end

  # What a full request for the URL shows: every row through the cursor, then the next page.
  def records
    @records ||= through_cursor + next_records
  end

  # What the next-page frame appends: the rows after the cursor, or the first page without one.
  def next_records
    @next_records ||= begin
      rows = (cursor? ? after_cursor : @rows).limit(SIZE + 1).to_a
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
    "#{write_cursor(last)}_#{last.id}" if last
  end

  private
    def cursor? = !@key.nil?

    def through_cursor
      cursor? ? compared(@descending ? :gteq : :lteq).to_a : []
    end

    def after_cursor
      compared(@descending ? :lt : :gt)
    end

    # WHY: built from Arel nodes rather than a SQL string, so the column a subclass names reaches the query as a quoted attribute, never as interpolated text, and the cursor's values are quoted by the adapter.
    def compared(operator)
      table = @rows.arel_table
      row = Arel::Nodes::Grouping.new([ table[column], table[:id] ])
      cursor = Arel::Nodes::Grouping.new([ Arel::Nodes.build_quoted(@key), Arel::Nodes.build_quoted(@id) ])
      @rows.where(row.public_send(operator, cursor))
    end
end
