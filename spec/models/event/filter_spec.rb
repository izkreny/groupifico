require "rails_helper"

RSpec.describe Event::Filter do
  let(:member) { create(:member, :active) }

  def upcoming(**attributes)
    create(:event, :from_the_future, group: member.group, creator: member, status: :confirmed, **attributes)
  end

  def names(filter)
    filter.apply(member.group.events).map(&:name)
  end

  describe ".from" do
    # WHY: #460 AC10. The URL is the only place a filter lives, so a link's parameters are the whole filter.
    it "reads the list and filters from the URL's parameters" do
      filter = described_class.from(member, ActionController::Parameters.new(scope: "past", category: %w[ rehearsal gig ], answer: %w[ unanswered ]), may_edit: false, may_edit_managed: false, may_answer: true)

      expect([ filter.scope, filter.categories, filter.answers ]).to eq [ "past", %w[ gig rehearsal ], %w[ unanswered ] ]
    end

    # WHY: #460 AC9. A URL with no filter in it is Upcoming with nothing on.
    it "is Upcoming with no filters when the URL carries none" do
      filter = described_class.from(member, ActionController::Parameters.new(group_id: member.group_id), may_edit: false, may_edit_managed: false, may_answer: true)

      expect([ filter.scope, filter.categories, filter.answers, filter.managed?, filter.narrowed? ]).to eq [ nil, [], [], false, false ]
    end

    # WHY: #462 AC3. Upcoming stays the default for a member who oversees the events too, To do being a tab they open rather than the one they land on.
    it "is Upcoming for a member who oversees the events when the URL names no list" do
      filter = described_class.from(member, ActionController::Parameters.new(group_id: member.group_id), may_edit: true, may_edit_managed: false, may_answer: true)

      expect(filter.scope).to be_nil
    end
  end

  describe "#offered_tabs" do
    # WHY: GHI-502 AC1. To do comes third, after Past, for every member, since it lists what waits on that member; compared as pairs because a hash compares equal whatever its order.
    it "offers To do third, after Past, to a member who does not oversee the events" do
      expect(described_class.new(member).offered_tabs.to_a).to eq [ [ nil, "Upcoming" ], [ "past", "Past" ], [ "to_do", "To do" ], [ "canceled", "Canceled" ] ]
    end
  end

  describe ".new" do
    context "with values the list does not offer" do
      # WHY: #460 AC11. A value outside the sheet's choices is ignored, so it narrows nothing and can never be written back.
      it "drops a list, a category and an answer the sheet does not offer" do
        filter = described_class.new(member, scope: "archived", categories: %w[ gig party ], answers: %w[ yes perhaps ])

        expect([ filter.scope, filter.categories, filter.answers ]).to eq [ nil, %w[ gig ], %w[ yes ] ]
      end

      # WHY: #460 AC3 and AC11. "Managed by me" is offered only to someone who manages one of the group's events, so anyone else's is dropped.
      it "drops the managed filter for a member who manages none of the group's events" do
        filter = described_class.new(member, managed: "1")

        expect([ filter.managed_offered?, filter.managed? ]).to eq [ false, false ]
      end

      it "keeps the managed filter for a member who manages one of the group's events" do
        upcoming(manager: member)

        filter = described_class.new(member, managed: "1")

        expect([ filter.managed_offered?, filter.managed? ]).to eq [ true, true ]
      end

      # WHY: #460 AC11. The sheet sends "1" and nothing else, so any other value is one the list does not offer.
      it "drops a managed value the sheet does not send" do
        upcoming(manager: member)

        expect([ described_class.new(member, managed: "no").managed?, described_class.new(member, managed: "banana").managed? ]).to eq [ false, false ]
      end

      # WHY: #495 AC2. "Created by me" is offered only to someone who created one of the group's events, so anyone else's is dropped and the list reads as though it were absent.
      it "drops the created filter for a member who created none of the group's events" do
        create(:event, :from_the_future, group: member.group, creator: create(:member, :active, group: member.group), status: :confirmed, name: "Advent concert")

        filter = described_class.new(member, created: "1")

        expect([ filter.created_offered?, filter.created?, names(filter) ]).to eq [ false, false, [ "Advent concert" ] ]
      end

      # WHY: #495 AC1. Someone who created one of the group's events is offered the pick, and their pick is kept.
      it "keeps the created filter for a member who created one of the group's events" do
        upcoming

        filter = described_class.new(member, created: "1")

        expect([ filter.created_offered?, filter.created? ]).to eq [ true, true ]
      end

      # WHY: #495 AC2. The sheet sends "1" and nothing else, so any other value is one the list does not offer.
      it "drops a created value the sheet does not send" do
        upcoming

        expect([ described_class.new(member, created: "no").created?, described_class.new(member, created: "banana").created? ]).to eq [ false, false ]
      end
    end
  end

  describe "#apply" do
    it "narrows the upcoming list to the categories picked" do
      upcoming(name: "Advent concert", category: :gig)
      upcoming(name: "Section rehearsal", category: :rehearsal)

      expect(names(described_class.new(member, categories: %w[ gig ]))).to eq [ "Advent concert" ]
    end

    # WHY: #460 AC3. Choosing it narrows the list to the events the member manages.
    it "narrows the list to the events the member manages" do
      upcoming(name: "Advent concert", manager: member)
      upcoming(name: "Christmas concert")

      expect(names(described_class.new(member, managed: "1"))).to eq [ "Advent concert" ]
    end

    # WHY: #495 AC3. Choosing it narrows the list to the events the member created.
    it "narrows the list to the events the member created" do
      upcoming(name: "Advent concert")
      upcoming(name: "Christmas concert", creator: create(:member, :active, group: member.group))

      expect(names(described_class.new(member, created: "1"))).to eq [ "Advent concert" ]
    end

    # WHY: #495 AC3. It narrows whichever tab is open, and together with every other filter rather than in place of one.
    it "narrows another tab to the events the member created, with every other filter on" do
      other = create(:member, :active, group: member.group)
      mine = create(:event, :from_the_past, group: member.group, creator: member, manager: member, name: "Autumn fair", category: :gig, status: :confirmed)
      theirs = create(:event, :from_the_past, group: member.group, creator: other, manager: member, name: "Summer gig", category: :gig, status: :confirmed)
      create(:registration, member:, event: mine, answer: :yes)
      create(:registration, member:, event: theirs, answer: :yes)

      expect(names(described_class.new(member, scope: "past", categories: %w[ gig ], answers: %w[ yes ], managed: "1", created: "1"))).to eq [ "Autumn fair" ]
    end

    it "narrows the list to the events the member answered as picked" do
      create(:registration, member:, event: upcoming(name: "Advent concert"), answer: :yes)
      create(:registration, member:, event: upcoming(name: "Christmas concert"), answer: :no)

      expect(names(described_class.new(member, answers: %w[ yes ]))).to eq [ "Advent concert" ]
    end

    # WHY: "Unanswered" is a place on the list with no answer yet, so an event the member is not listed on has nothing of theirs to match.
    # WHY: GHI-729 AC8.
    it "lists under Unanswered the member's registrations with no answer yet, asked or not, and no event they are not listed on" do
      create(:registration, member:, event: upcoming(name: "Advent concert", starts_at: 10.days.from_now), answer: :unanswered)
      create(:registration, member:, event: upcoming(name: "Christmas concert", starts_at: 20.days.from_now), answer: :unanswered, answer_requested_at: 1.day.ago)
      create(:registration, member:, event: upcoming(name: "Epiphany concert", starts_at: 30.days.from_now), answer: :maybe)
      upcoming(name: "New year's gig")

      expect(names(described_class.new(member, answers: %w[ unanswered ]))).to eq [ "Advent concert", "Christmas concert" ]
    end

    it "keeps the filters on another list" do
      create(:event, :from_the_past, group: member.group, creator: member, name: "Autumn fair", category: :gig)
      create(:event, :from_the_past, group: member.group, creator: member, name: "Full rehearsal", category: :rehearsal)

      expect(names(described_class.new(member, scope: "past", categories: %w[ gig ]))).to eq [ "Autumn fair" ]
    end

    # WHY: GHI-608 AC4. Events sharing a start keep one order, the earlier saved first, so a cursor on `starts_at` and `id` cuts the list at exactly one place.
    it "lists events sharing a start on Upcoming in the order they were saved" do
      starts_at = Time.utc(2030, 1, 1, 18)
      upcoming(name: "First saved", starts_at:, ends_at: starts_at + 1.hour)
      upcoming(name: "Second saved", starts_at:, ends_at: starts_at + 1.hour)

      expect(names(described_class.new(member))).to eq [ "First saved", "Second saved" ]
    end

    # WHY: GHI-608 AC4. Past reads newest first, so a tie reads the later saved first, `id` running the same way as `starts_at`.
    it "lists events sharing a start on Past with the later saved first" do
      starts_at = Time.utc(2020, 1, 1, 18)
      create(:event, group: member.group, creator: member, name: "First saved", status: :concluded, starts_at:, ends_at: starts_at + 1.hour)
      create(:event, group: member.group, creator: member, name: "Second saved", status: :concluded, starts_at:, ends_at: starts_at + 1.hour)

      expect(names(described_class.new(member, scope: "past"))).to eq [ "Second saved", "First saved" ]
    end

    # WHY: #462 AC1. Every unconfirmed event, ahead or ended, and every ended one still confirmed, oldest first so the longest waiting leads; nothing concluded, and no confirmed event still ahead.
    it "lists on To do every unconfirmed event and every ended one still confirmed, oldest first" do
      create(:event, group: member.group, creator: member, name: "Autumn fair", status: :unconfirmed, starts_at: 20.days.ago, ends_at: 20.days.ago + 2.hours)
      create(:event, group: member.group, creator: member, name: "Harvest gig", status: :confirmed, starts_at: 5.days.ago, ends_at: 5.days.ago + 2.hours)
      create(:event, group: member.group, creator: member, name: "Summer gig", status: :concluded, starts_at: 10.days.ago, ends_at: 10.days.ago + 2.hours)
      upcoming(name: "Winter gala", status: :unconfirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
      upcoming(name: "Advent concert")

      expect(names(described_class.new(member, may_edit: true, scope: "to_do"))).to eq [ "Autumn fair", "Harvest gig", "Winter gala" ]
    end

    # WHY: #462 AC6. The sheet's filters narrow To do like any other list.
    it "narrows To do to the categories picked" do
      create(:event, :from_the_past, group: member.group, creator: member, name: "Autumn fair", category: :gig, status: :confirmed)
      create(:event, :from_the_past, group: member.group, creator: member, name: "Full rehearsal", category: :rehearsal, status: :confirmed)

      expect(names(described_class.new(member, may_edit: true, scope: "to_do", categories: %w[ gig ]))).to eq [ "Autumn fair" ]
    end

    context "with the questions put to the member" do
      # WHY: an ended event still confirmed and an unconfirmed one ahead, which wait on whoever runs the events, beside this member's own registrations: a maybe on an ended event, two unanswered ones ahead, and a no ahead, which asks nothing.
      before do
        create(:event, :from_the_past, group: member.group, creator: member, name: "Harvest gig", status: :confirmed, starts_at: 5.days.ago.change(hour: 18))
        upcoming(name: "Winter gala", status: :unconfirmed, starts_at: 9.days.from_now.change(hour: 18))
        create(:registration, member:, event: upcoming(name: "Advent concert", starts_at: 20.days.from_now.change(hour: 18)), answer: :unanswered)
        create(:registration, member:, event: upcoming(name: "Christmas concert", starts_at: 30.days.from_now.change(hour: 18)), answer: :no)
        unsure = create(:event, group: member.group, creator: member, name: "Autumn fair", status: :confirmed, starts_at: 20.days.ago.change(hour: 18), ends_at: 20.days.ago.change(hour: 20))
        travel_to(unsure.starts_at - 1.day) { create(:registration, member:, event: unsure, answer: :maybe) }
        requested = upcoming(name: "New year's gig", status: :unconfirmed, starts_at: 40.days.from_now.change(hour: 18))
        create(:registration, member:, event: requested, answer: :unanswered)
      end

      # WHY: GHI-502 AC2, AC3 and AC6. A member who does not oversee the events gets the events whose row asks them a question, oldest first, and none of the events waiting on whoever runs them.
      it "lists on To do the events asking the member a question, oldest first" do
        expect(names(described_class.new(member, may_answer: true, scope: "to_do"))).to eq [ "Autumn fair", "Advent concert", "New year's gig" ]
      end

      # WHY: GHI-502 AC5 and AC6. A member who also runs the events gets both reasons in one list, oldest first, the unconfirmed event that also asks them a question listed once.
      it "lists on To do both reasons in one list for a member who oversees the events" do
        expect(names(described_class.new(member, may_answer: true, may_edit: true, scope: "to_do"))).to eq [ "Autumn fair", "Harvest gig", "Winter gala", "Advent concert", "New year's gig" ]
      end

      # WHY: GHI-502 Q1 on #526. A paused member may not answer, so no row asks them anything and their own reason adds nothing.
      it "leaves the member's own questions off To do while they may not answer" do
        expect(names(described_class.new(member, scope: "to_do"))).to be_empty
      end
    end

    context "with the events the member manages" do
      # WHY: an ended event still confirmed and an unconfirmed one ahead that this member manages, one of theirs already concluded, an unconfirmed one another member manages and an ended one still confirmed that nobody manages.
      before do
        create(:event, :from_the_past, group: member.group, creator: member, manager: member, name: "Harvest gig", status: :confirmed, starts_at: 5.days.ago.change(hour: 18))
        upcoming(manager: member, name: "Winter gala", status: :unconfirmed, starts_at: 9.days.from_now.change(hour: 18))
        create(:event, :from_the_past, group: member.group, creator: member, manager: member, name: "Summer gig", status: :concluded, starts_at: 10.days.ago.change(hour: 18))
        upcoming(manager: create(:member, :active, group: member.group), name: "Advent concert", status: :unconfirmed, starts_at: 20.days.from_now.change(hour: 18))
        create(:event, :from_the_past, group: member.group, creator: member, name: "Autumn fair", status: :confirmed, starts_at: 20.days.ago.change(hour: 18))
      end

      # WHY: GHI-529 AC1. A manager holding no events role gets on To do every event they manage that is unconfirmed, or ended and still confirmed, oldest first.
      it "lists on To do the waiting events the member manages, oldest first" do
        expect(names(described_class.new(member, may_edit_managed: true, scope: "to_do"))).to eq [ "Harvest gig", "Winter gala" ]
      end

      # WHY: GHI-529 AC2. Managing one event is a grant on that event alone, so a waiting event somebody else manages, or nobody does, stays off their To do.
      it "leaves off To do the waiting events somebody else manages or nobody does" do
        expect(names(described_class.new(member, may_edit_managed: true, scope: "to_do")) & [ "Advent concert", "Autumn fair" ]).to be_empty
      end

      # WHY: GHI-529 AC5. A member who oversees the events still gets every waiting event, whether they manage it or not.
      it "lists on To do every waiting event for a member who oversees the events, whoever manages it" do
        expect(names(described_class.new(member, may_edit: true, may_edit_managed: true, scope: "to_do"))).to eq [ "Autumn fair", "Harvest gig", "Winter gala", "Advent concert" ]
      end
    end
  end

  describe "#counts" do
    # WHY: #484 AC12. Each tab counts what it would list with every filter on, and a list with nothing on it counts zero rather than dropping out.
    it "counts each list under the filters that are on, a list with none of them at zero" do
      upcoming(name: "Advent concert", category: :gig)
      upcoming(name: "Section rehearsal", category: :rehearsal)
      create(:event, :from_the_past, group: member.group, creator: member, name: "Autumn fair", category: :gig)

      expect(described_class.new(member, categories: %w[ gig ]).counts(member.group.events)).to eq({ nil => 1, "past" => 1, "to_do" => 0, "canceled" => 0 })
    end

    # WHY: #462 AC8. To do carries its count like every other tab, an event on it counted on its dated list too.
    it "counts To do beside the other lists for a member who oversees the events" do
      upcoming(name: "Advent concert", category: :gig)
      create(:event, :from_the_past, group: member.group, creator: member, name: "Autumn fair", category: :gig, status: :confirmed)
      create(:event, :from_the_past, group: member.group, creator: member, name: "Summer gig", category: :gig, status: :concluded)

      expect(described_class.new(member, may_edit: true, categories: %w[ gig ]).counts(member.group.events)).to eq({ nil => 1, "to_do" => 1, "past" => 2, "canceled" => 0 })
    end

    # WHY: GHI-529 AC3. A manager's To do counts the waiting events they manage, which is what it lists, and not the one somebody else manages.
    it "counts on To do the waiting events the member manages" do
      upcoming(manager: member, name: "Winter gala", status: :unconfirmed)
      create(:event, :from_the_past, group: member.group, creator: member, manager: member, name: "Harvest gig", status: :confirmed)
      upcoming(manager: create(:member, :active, group: member.group), name: "Advent concert", status: :unconfirmed)

      expect(described_class.new(member, may_edit_managed: true).counts(member.group.events)["to_do"]).to eq 2
    end

    # WHY: #495 AC4. The created filter counts toward every tab, as every other filter does.
    it "counts each list under the created filter" do
      other = create(:member, :active, group: member.group)
      upcoming(name: "Advent concert")
      upcoming(name: "Christmas concert", creator: other)
      create(:event, :from_the_past, group: member.group, creator: other, name: "Autumn fair")

      expect(described_class.new(member, created: "1").counts(member.group.events)).to eq({ nil => 1, "past" => 0, "to_do" => 0, "canceled" => 0 })
    end
  end

  describe "#whos_coming?" do
    # WHY: GHI-527 AC1. A member who may edit the group's events judges what waits on them on To do by who is coming.
    it "holds on To do for a member who may edit the group's events" do
      expect(described_class.new(member, may_edit: true, scope: "to_do").whos_coming?).to be true
    end

    # WHY: GHI-527 AC3. Nobody else's To do carries the line, a manager who may edit only their own events included.
    it "does not hold on To do for a member who may not edit the group's events" do
      expect(described_class.new(member, may_edit: false, may_edit_managed: true, may_answer: true, scope: "to_do").whos_coming?).to be false
    end

    # WHY: GHI-527 AC4. The line belongs to To do alone, whoever opens the other lists.
    it "does not hold on Upcoming, Past or Canceled, even for a member who may edit the group's events" do
      expect([ described_class.new(member, may_edit: true).whos_coming?, described_class.new(member, may_edit: true, scope: "past").whos_coming?, described_class.new(member, may_edit: true, scope: "canceled").whos_coming? ]).to eq [ false, false, false ]
    end
  end

  describe "#narrowed?" do
    # WHY: #460 AC7. The funnel says whether anything hides events from the list picked, and the list itself never does.
    it "is false for a list alone and true once a filter is on" do
      expect([ described_class.new(member, scope: "past").narrowed?, described_class.new(member, scope: "past", answers: %w[ maybe ]).narrowed? ]).to eq [ false, true ]
    end

    # WHY: #460 AC7 names the managed filter as one of the three that turn the funnel primary.
    it "is true with only the managed filter on" do
      upcoming(manager: member)

      expect(described_class.new(member, managed: "1").narrowed?).to be true
    end

    # WHY: #495 AC4. The created filter lights the funnel like every other filter.
    it "is true with only the created filter on" do
      upcoming

      expect(described_class.new(member, created: "1").narrowed?).to be true
    end
  end

  describe "#cleared" do
    # WHY: #460 AC5. Clear all drops every filter and keeps the tab, since the tab is not a filter.
    it "keeps the list and nothing else" do
      expect(described_class.new(member, scope: "past", categories: %w[ gig ], answers: %w[ yes ]).cleared).to eq({ scope: "past" })
    end
  end

  describe "#chips" do
    it "names each filter in sheet order, with the parameters that remove it alone" do
      filter = described_class.new(member, scope: "past", categories: %w[ rehearsal gig ], answers: %w[ no ])

      expect(filter.chips).to eq [
        [ "Gig", { scope: "past", category: %w[ rehearsal ], answer: %w[ no ] } ],
        [ "Rehearsal", { scope: "past", category: %w[ gig ], answer: %w[ no ] } ],
        [ "No", { scope: "past", category: %w[ gig rehearsal ] } ]
      ]
    end

    # WHY: #460 AC5. The managed chip's ✕ has to drop the managed filter alone, like every other chip's.
    it "gives the managed chip the parameters that drop it alone" do
      upcoming(manager: member)

      expect(described_class.new(member, categories: %w[ gig ], managed: "1").chips).to eq [
        [ "Gig", { managed: "1" } ],
        [ "Managed by me", { category: %w[ gig ] } ]
      ]
    end

    # WHY: #495 AC4. The created chip's ✕ drops the created filter alone, and it leads the managed chip as the sheet orders them.
    it "gives the created chip the parameters that drop it alone" do
      upcoming(manager: member)

      expect(described_class.new(member, categories: %w[ gig ], managed: "1", created: "1").chips).to eq [
        [ "Gig", { managed: "1", created: "1" } ],
        [ "Created by me", { category: %w[ gig ], managed: "1" } ],
        [ "Managed by me", { category: %w[ gig ], created: "1" } ]
      ]
    end
  end
end
