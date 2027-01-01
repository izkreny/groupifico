require 'rails_helper'

RSpec.describe EventsHelper, type: :helper do
  describe "#answer_prompt" do
    it "puts the question in the present about an event still ahead" do
      freeze_time do
        expect(helper.answer_prompt(build(:event, starts_at: 1.hour.from_now, ends_at: 2.hours.from_now))).to eq "Are you coming?"
      end
    end

    it "puts the question in the past about an event that has ended" do
      freeze_time do
        expect(helper.answer_prompt(build(:event, starts_at: 2.hours.ago, ends_at: 1.hour.ago))).to eq "Did you go?"
      end
    end
  end

  # WHY: GHI-729 AC4.
  describe "#answer_statement" do
    it "states a yes and a no in the present about an event still ahead" do
      freeze_time do
        ahead = build(:event, starts_at: 1.hour.from_now, ends_at: 2.hours.from_now)

        expect(helper.answer_statement(build(:registration, event: ahead, answer: :yes))).to eq "You’re coming"
        expect(helper.answer_statement(build(:registration, event: ahead, answer: :no))).to eq "You’re not coming"
      end
    end

    it "states a yes and a no in the past about an event that has ended" do
      freeze_time do
        over = build(:event, starts_at: 2.hours.ago, ends_at: 1.hour.ago)

        expect(helper.answer_statement(build(:registration, event: over, answer: :yes))).to eq "You went"
        expect(helper.answer_statement(build(:registration, event: over, answer: :no))).to eq "You didn’t go"
      end
    end
  end

  describe "#event_kicker" do
    it "counts down to an event that has not started" do
      freeze_time do
        event = build(:event, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 1.hour)

        expect(helper.event_kicker(event)).to eq "Next up · in 2 days"
      end
    end

    # WHY: #459 AC11. The home's two cards are told apart by their kicker, so each names its category.
    it "names the category of a rehearsal or a gig still ahead" do
      freeze_time do
        rehearsal = build(:event, :rehearsal, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 1.hour)
        gig = build(:event, :gig, starts_at: 5.days.from_now, ends_at: 5.days.from_now + 1.hour)

        expect([ helper.event_kicker(rehearsal), helper.event_kicker(gig) ]).to eq [ "Next rehearsal · in 2 days", "Next gig · in 5 days" ]
      end
    end

    # The distance to the end rather than to the start: `time_ago_in_words` measures a distance and
    # never a direction, so the old line read "in about 1 hour" about an hour that had already gone.
    it "counts down to the end of an event that is running" do
      freeze_time do
        event = build(:event, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)

        expect(helper.event_kicker(event)).to eq "Happening now · ends in about 1 hour"
      end
    end
  end

  describe "#event_credits" do
    it "names the manager and the creator, joined by a dot" do
      alice = create(:member, user: create(:user, :with_full_profile, first_name: "Alice", last_name: "Bird"))
      ben = create(:member, group: alice.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
      event = create(:event, group: alice.group, creator: alice, manager: ben)
      Current.session = alice.user.sessions.create!

      expect(Nokogiri::HTML(helper.event_credits(event)).text).to eq "Managed by Ben C. · Created by Alice B."
    end

    it "trims each name, carrying it whole in the link's title" do
      alice = create(:member, user: create(:user, :with_full_profile, first_name: "Alice", last_name: "Bird"))
      ben = create(:member, group: alice.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
      event = create(:event, group: alice.group, creator: alice, manager: ben)
      Current.session = alice.user.sessions.create!

      expect(Nokogiri::HTML(helper.event_credits(event)).css("a").map { [ it["title"], it.classes.include?("truncate") ] }).to eq [ [ "Ben C.", true ], [ "Alice B.", true ] ]
    end

    # WHY: GHI-568 AC3, trimmed on the owner's order in review.
    it "trims an unlinked name too, carrying it whole in its title" do
      alice = create(:member, user: create(:user, :with_full_profile, first_name: "Alice", last_name: "Bird"))
      ben = create(:member, :inactive, group: alice.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
      event = create(:event, group: alice.group, creator: alice, manager: ben)
      Current.session = alice.user.sessions.create!

      expect(Nokogiri::HTML(helper.event_credits(event)).css("span[title]").map { [ it.text, it["title"], it.classes.include?("truncate") ] }).to eq [ [ "Ben C.", "Ben C.", true ] ]
    end

    it "leaves the manager half out of an event with no manager" do
      alice = create(:member, user: create(:user, :with_full_profile, first_name: "Alice", last_name: "Bird"))
      event = create(:event, group: alice.group, creator: alice)
      Current.session = alice.user.sessions.create!

      expect(Nokogiri::HTML(helper.event_credits(event)).text).to eq "Created by Alice B."
    end

    # A creator removed from the group leaves `creator_id` pointing at nobody, since the column
    # carries no foreign key, and with no manager either there is nobody left to credit.
    it "is nil when neither a manager nor the creator is there to name" do
      event = create(:event)
      event.creator.destroy!

      expect(helper.event_credits(event.reload)).to be_nil
    end
  end

  describe "#event_schedule_range" do
    context "when the event starts and ends on the same day" do
      it "prints the day, then the time range" do
        event = build(:event, starts_at: Time.zone.parse("2026-09-02 19:00"), ends_at: Time.zone.parse("2026-09-02 21:00"))

        expect(helper.event_schedule_range(event)).to eq "Wed 2 Sep · 19:00–21:00"
      end
    end

    context "when the event spans more than one day" do
      it "prints the second day as well" do
        event = build(:event, starts_at: Time.zone.parse("2026-09-02 19:00"), ends_at: Time.zone.parse("2026-09-03 02:00"))

        expect(helper.event_schedule_range(event)).to eq "Wed 2 Sep · 19:00 – Thu 3 Sep · 02:00"
      end
    end
  end

  describe "#event_schedule_start" do
    it "prints the day and the start time, for the compact row" do
      event = build(:event, starts_at: Time.zone.parse("2026-09-07 10:00"), ends_at: Time.zone.parse("2026-09-07 11:30"))

      expect(helper.event_schedule_start(event)).to eq "Mon 7 Sep · 10:00"
    end
  end

  describe "#event_status_line" do
    it "folds the category into the status" do
      event = build(:event, status: :confirmed, category: :rehearsal)

      expect(helper.event_status_line(event)).to eq "Confirmed rehearsal"
    end

    it "leaves the status standing alone when the category is other" do
      event = build(:event, status: :confirmed, category: :other)

      expect(helper.event_status_line(event)).to eq "Confirmed"
    end
  end


  describe "#event_statuses" do
    it "gives each enum status its label and its own legend icon, in enum order" do
      choices = [
        %w[ Unconfirmed unconfirmed unconfirmed ], %w[ Confirmed confirmed confirmed ],
        %w[ Concluded concluded concluded ], %w[ Canceled canceled canceled ]
      ]

      expect(helper.event_statuses).to eq(choices)
    end
  end

  describe "#event_categories" do
    it "pairs each enum category with its label, in enum order" do
      expect(helper.event_categories).to eq [ %w[ Other other ], %w[ Rehearsal rehearsal ], %w[ Gig gig ] ]
    end
  end

  describe "#where_choice_label" do
    it "reads as the name, then the street and number" do
      address = build_stubbed(:address, name: "Community Hall, Room 2", street_name: "Obala", building_number: "14")

      expect(helper.where_choice_label(address)).to eq "Community Hall, Room 2 — Obala 14"
    end

    it "is the name alone for an address with no street" do
      address = build_stubbed(:address, name: "The park", street_name: nil, building_number: nil)

      expect(helper.where_choice_label(address)).to eq "The park"
    end
  end

  describe "#manager_choices" do
    it "offers the group's active members and then nobody" do
      group = create(:group)
      ada = create(:member, :active, group:, user: create(:user, :with_full_profile, first_name: "Ada", last_name: "Lovelace"))
      create(:member, :paused, group:)
      create(:member, :active)

      expect(helper.manager_choices(build(:event, group:))).to eq [ [ "Ada Lovelace", ada.id ], [ "nobody", "" ] ]
    end

    # A select with no option matching the stored value submits its first option, so a manager
    # missing from the list would be replaced on the next save by whoever happened to be first.
    it "keeps the event's own manager on the list after their membership is paused" do
      group = create(:group)
      zoe = create(:member, :paused, group:, user: create(:user, :with_full_profile, first_name: "Zoe", last_name: "Zimmer"))

      expect(helper.manager_choices(build(:event, group:, manager: zoe))).to eq [ [ "Zoe Zimmer", zoe.id ], [ "nobody", "" ] ]
    end
  end
end
