require "rails_helper"

RSpec.describe Event::Page do
  let(:member) { create(:member, :active) }

  def event(name, starts_at, status: :confirmed)
    create(:event, group: member.group, creator: member, name:, starts_at:, ends_at: starts_at + 1.hour, status:)
  end

  def upcoming_days(days) = days.map { event("Day #{it}", Time.utc(2030, 1, it, 18)) }

  def page(scope: nil, after: nil, **filter)
    filter = Event::Filter.new(member, scope:, **filter)
    described_class.new(filter.apply(member.group.events), after:, descending: filter.descending?)
  end

  def names(events) = events.map(&:name)

  describe "#next_records" do
    # WHY: GHI-608 AC1. A tab opens on its first 10 events in its own order.
    it "is the tab's first 10 events, with more to follow when an eleventh waits" do
      upcoming_days(1..11)

      first = page

      expect([ names(first.next_records), first.more? ]).to eq [ (1..10).map { "Day #{it}" }, true ]
    end

    # WHY: GHI-608 AC1. Ten events fill the first page and nothing follows them.
    it "has nothing to follow when the tab holds exactly 10 events" do
      upcoming_days(1..10)

      expect(page.more?).to be false
    end

    # WHY: GHI-608 AC2. The next page is the 10 events after the last one shown.
    it "is the events after the cursor on an ascending tab" do
      upcoming_days(1..12)

      second = page(after: page.next_cursor)

      expect([ names(second.next_records), second.more? ]).to eq [ [ "Day 11", "Day 12" ], false ]
    end

    # WHY: GHI-608 AC2. Past reads newest first, so its next page is the older events.
    it "is the events before the cursor on a descending tab" do
      (1..12).each { event("Night #{it}", Time.utc(2020, 1, it, 18), status: :concluded) }

      second = page(scope: "past", after: page(scope: "past").next_cursor)

      expect(names(second.next_records)).to eq [ "Night 2", "Night 1" ]
    end

    # WHY: GHI-608 AC4. Four events share a start across the page boundary, so only `id` tells the tenth from the eleventh.
    it "lists once each event that shares a start across the page boundary" do
      upcoming_days(1..8)
      (1..4).each { event("Tied #{it}", Time.utc(2030, 1, 20, 18)) }

      second = page(after: page.next_cursor)

      expect(names(second.next_records)).to eq [ "Tied 3", "Tied 4" ]
    end

    # WHY: GHI-608 AC4 and N5. SQLite stores a start with a fraction of a second to six digits, so a cursor rounded to the second would sort before its own row and list it again.
    it "lists the boundary event once when its start carries a fraction of a second" do
      upcoming_days(1..9)
      event("Half past", Time.utc(2030, 1, 20, 18, 0, 0.5r))
      event("Next", Time.utc(2030, 1, 21, 18))

      second = page(after: page.next_cursor)

      expect(names(second.next_records)).to eq [ "Next" ]
    end

    # WHY: GHI-608 AC3. Events leaving the tab ahead of the cursor, as answering them takes them off To do, change nothing after it.
    it "skips no event when events ahead of the cursor leave the tab" do
      days = upcoming_days(1..12)
      cursor = page.next_cursor
      days.first(3).each { it.update!(status: :canceled) }

      expect(names(page(after: cursor).next_records)).to eq [ "Day 11", "Day 12" ]
    end

    # WHY: GHI-608 AC3. To do joins its reasons with `or`, and the cursor has to narrow every one of them.
    it "is the events after the cursor on To do, whichever reason put each there" do
      (1..6).each { event("Unconfirmed #{it}", Time.utc(2030, 1, it * 2, 18), status: :unconfirmed) }
      (1..6).each { create(:registration, member:, status: :response_requested, event: event("Asked #{it}", Time.utc(2030, 1, it * 2 + 1, 18))) }

      second = page(scope: "to_do", may_edit: true, may_answer: true, after: page(scope: "to_do", may_edit: true, may_answer: true).next_cursor)

      expect(names(second.next_records)).to eq [ "Unconfirmed 6", "Asked 6" ]
    end
  end

  describe "#records" do
    # WHY: GHI-608 AC5. A reload of the URL a "Load more" left shows every event the reader had loaded.
    it "is every event through the cursor and then the next page" do
      upcoming_days(1..25)

      expect(names(page(after: page.next_cursor).records)).to eq (1..20).map { "Day #{it}" }
    end

    # WHY: GHI-608 AC5. A cursor that does not parse into a stored start and an id names no position, so the tab starts at the top.
    it "is the first page when the cursor is not a cursor at all" do
      upcoming_days(1..11)

      expect(names(page(after: "garbage").records)).to eq (1..10).map { "Day #{it}" }
    end

    # WHY: GHI-608 AC5. An ISO 8601 time is not the text SQLite stores, so it would compare unequal to every row's own start.
    it "is the first page when the cursor's time is written as ISO 8601" do
      upcoming_days(1..11)

      expect(names(page(after: "2030-01-05T18:00:00_5").records)).to eq (1..10).map { "Day #{it}" }
    end

    # WHY: GHI-608 AC5. A time without an id cannot break a tie on `starts_at`, so it names no single position.
    it "is the first page when the cursor carries no id" do
      upcoming_days(1..11)

      expect(names(page(after: "2030-01-05 18:00:00").records)).to eq (1..10).map { "Day #{it}" }
    end
  end

  describe "#next_cursor" do
    # WHY: GHI-608 N5. The cursor carries the start exactly as stored, so it compares as the text its row holds.
    it "names the last event shown by its start as stored and its id" do
      days = upcoming_days(1..10)

      expect(page.next_cursor).to eq "2030-01-10 18:00:00_#{days.last.id}"
    end
  end
end
