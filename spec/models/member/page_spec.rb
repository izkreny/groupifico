require "rails_helper"

RSpec.describe Member::Page do
  let(:group) { create(:group) }

  # WHY: the Croatian alphabet's order, which the stored key sorts by, written out by hand: dž, lj and nj are letters of their own.
  let(:croatian) { %w[ Cvitan Čačić Ćurić Dukić Džaja Đurić Lukić Ljubić Novak Njegovan Sabo Šarić Zorić Žužul ] }

  def inactive(last_name, first_name: "Ana")
    create(:member, :inactive, group:, user: create(:user, first_name:, last_name:))
  end

  def page(after: nil)
    described_class.new(group.members.where(status: "inactive").alphabetically.includes(user: :profile), after:)
  end

  def names(members) = members.map { it.user.profile.last_name }

  describe "#next_records" do
    # WHY: GHI-609 AC1. The tab opens on its first 10 members, with more owed while an eleventh waits.
    it "is the tab's first 10 members, with more to follow when an eleventh waits" do
      croatian.first(11).reverse_each { inactive(it) }

      first = page

      expect([ names(first.next_records), first.more? ]).to eq [ croatian.first(10), true ]
    end

    # WHY: GHI-609 AC1. Ten members fill the first page and nothing follows them.
    it "has nothing to follow when the tab holds exactly 10 members" do
      croatian.first(10).each { inactive(it) }

      expect(page.more?).to be false
    end

    # WHY: GHI-609 AC1. The next page is the members after the last one shown.
    it "is the members after the cursor" do
      croatian.first(12).each { inactive(it) }

      second = page(after: page.next_cursor)

      expect([ names(second.next_records), second.more? ]).to eq [ %w[ Sabo Šarić ], false ]
    end

    # WHY: GHI-609 AC2. Read top to bottom, the pages list the tab in the Croatian alphabet's order, created out of it so the `id` alone cannot pass.
    it "lists the tab across its pages in the Croatian alphabet's order" do
      croatian.reverse_each { inactive(it) }

      second = page(after: page.next_cursor)

      expect(names(page.next_records + second.next_records)).to eq croatian
    end

    # WHY: GHI-609 AC2. Four members share a name across the page boundary, so only `id` tells the tenth from the eleventh.
    it "lists once each member who shares a name across the page boundary" do
      croatian.first(8).each { inactive(it) }
      tied = (1..4).map { inactive("Novak", first_name: "Iva") }

      second = page(after: page.next_cursor)

      expect((page.next_records + second.next_records).last(4)).to eq tied
    end

    # WHY: GHI-609 AC3. Members who leave the tab above the cursor between two clicks shift nothing after it.
    it "skips no member when members above the cursor leave the tab" do
      members = croatian.map { inactive(it) }
      cursor = page.next_cursor
      members.first(3).each { it.update!(status: :active) }

      expect(names(page(after: cursor).next_records)).to eq croatian.last(4)
    end

    # WHY: GHI-609 AC3. Members who join the tab above the cursor between two clicks shift nothing after it either.
    it "skips no member when members join the tab above the cursor" do
      croatian.each { inactive(it) }
      cursor = page.next_cursor
      %w[ Babić Čolić Lovrić ].each { inactive(it) }

      expect(names(page(after: cursor).next_records)).to eq croatian.last(4)
    end
  end

  describe "#records" do
    # WHY: GHI-609 AC4. A full request through a cursor draws every member through it, then the next page.
    it "is every member through the cursor, then the next 10" do
      croatian.each { inactive(it) }

      expect(names(page(after: page.next_cursor).records)).to eq croatian
    end

    # WHY: GHI-609 AC4. A cursor that does not parse, an odd count of hex digits here, draws the top of the tab.
    it "is the first page when the cursor does not parse" do
      croatian.each { inactive(it) }
      cursor = page.next_cursor

      expect(names(page(after: cursor.sub(/\A\h/, "")).records)).to eq croatian.first(10)
    end
  end
end
