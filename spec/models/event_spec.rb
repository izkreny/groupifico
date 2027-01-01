require 'rails_helper'

RSpec.describe Event, type: :model do
  describe "(associations)" do
    it { is_expected.to belong_to(:group) }
    it { is_expected.to belong_to(:creator).class_name("Member").with_foreign_key(:creator_id).inverse_of(:created_events) }
    it { is_expected.to belong_to(:manager).class_name("Member").with_foreign_key(:manager_id).inverse_of(:managed_events).optional }
    it { is_expected.to have_many(:registrations).dependent(:destroy) }
    it { is_expected.to belong_to(:address).optional.touch(true) }
    it { is_expected.to accept_nested_attributes_for(:address) }

    describe "nested attributes for address with ':reject_if' option" do
      it "does not build an address if all provided address attributes are empty" do
        event = build(:event, address_attributes: { name: "", city: "" })

        expect(event.address).to be_nil
      end

      it "builds an address if at least one of the provided address attributes is not empty" do
        event = build(:event, address_attributes: { name: "", city: "Ur" })

        expect(event.address).not_to be_nil
      end
    end

    describe "creator with a ':default' option" do
      it "fills the creator with the acting member" do
        member = create(:member)
        Current.session = member.user.sessions.create!
        Current.group   = member.group

        event = build(:event, group: member.group, creator: nil)

        expect(event).to be_valid
        expect(event.creator).to eq member
      end

      it "keeps a creator that was assigned explicitly" do
        member  = create(:member)
        another = create(:member, group: member.group)
        Current.session = member.user.sessions.create!
        Current.group   = member.group

        event = build(:event, group: member.group, creator: another)

        expect(event).to be_valid
        expect(event.creator).to eq another
      end

      # A member of some other group rather than a member of none: an unscoped lookup would find
      # this one and hand another group's member the event. `Current.group` is set to the event's
      # group so the example still fails for the reason it names rather than because nothing was
      # acting at all, which the example below covers separately.
      it "is invalid when the acting user's only membership is in another group" do
        outsider = create(:member)
        group    = create(:group)
        Current.session = outsider.user.sessions.create!
        Current.group   = group

        event = build(:event, group:, creator: nil)

        expect(event).to be_invalid
        expect(event.errors[:creator]).to include "must exist"
      end

      # The console, the job and `db/seeds.rb`: no request has named a group, so there is no acting
      # member to fill in and the required association refuses rather than guessing one from the
      # event's own group.
      it "is invalid when no group is being acted in" do
        member = create(:member)
        Current.session = member.user.sessions.create!

        event = build(:event, group: member.group, creator: nil)

        expect(event).to be_invalid
        expect(event.errors[:creator]).to include "must exist"
      end

      it "refuses a persisted event whose creator has been destroyed, rather than reassigning it" do
        event = create(:event)
        actor = create(:member, group: event.group)
        event.creator.destroy!
        Current.session = actor.user.sessions.create!
        Current.group   = event.group

        expect(event.reload).to be_invalid
        expect(event.errors[:creator]).to include "must exist"
      end
    end

    # The guarantee the `Current.member` default gave up, restored in the model. Each example here
    # assigns `creator` explicitly and sets no `Current`, so the default never runs: what is under
    # test is the validation, not the fill. No route reaches a mismatch - `EventsController#create`
    # builds through `@group.events.new` under `GroupScoped`, so the event's group and
    # `Current.group` always agree - which is why it is asserted here rather than through a request.
    describe "creator with an inclusion validation" do
      it "refuses a creator who belongs to another group" do
        group    = create(:group)
        outsider = create(:member)

        event = build(:event, group:, creator: outsider)

        expect(event).to be_invalid
        expect(event.errors[:creator]).to include "is not included in the list"
      end

      it "accepts a creator who belongs to the event's group" do
        member = create(:member)

        event = build(:event, group: member.group, creator: member)

        expect(event).to be_valid
      end

      it "refuses a creator when the event has no group at all" do
        member = create(:member)

        event = build(:event, group: nil, creator: member)

        expect(event).to be_invalid
        expect(event.errors[:creator]).to include "is not included in the list"
      end
    end
  end

  describe "(enums)" do
    it { is_expected.to define_enum_for(:status).with_values(unconfirmed: 0, confirmed: 1, concluded: 2, canceled: 3).with_default(:unconfirmed).validating }
    it { is_expected.to define_enum_for(:category).with_values(other: 0, rehearsal: 1, gig: 2).with_default(:other).validating }
  end

  describe "(validations)" do
    it "is invalid if the address is not valid" do
      valid_event_with_invalid_address = build(:event, address: build(:address, name: ""))

      expect(valid_event_with_invalid_address).to be_invalid
    end

    it "is invalid if the manager is not valid" do
      valid_event_with_invalid_manager = build(:event, manager: build(:member, user: nil))

      expect(valid_event_with_invalid_manager).to be_invalid
    end

    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:starts_at) }
    it { is_expected.to validate_presence_of(:ends_at) }
    it { is_expected.to validate_length_of(:name).is_at_most(250) }
    it { is_expected.to validate_length_of(:description).is_at_most(25_000) }

    it "is invalid if the event's end is before its start date and time" do
      invalid_event = build(:event, starts_at: Time.now, ends_at: Time.now - 1.hour)

      expect(invalid_event).to be_invalid
    end
  end

  # The pair is what pins the zone rather than either example alone: a single offset is shared by
  # dozens of zones, while +02:00 in July and +01:00 in January together are CET/CEST. Both read
  # the value that would be written, which is what a member typing 20:00 into the form submits.
  describe "(the application's time zone)" do
    it "reads a time submitted in July as CEST" do
      event = described_class.new(starts_at: "2026-07-01 20:00")

      expect(event.starts_at.utc.strftime("%H:%M")).to eq "18:00"
    end

    it "reads a time submitted in January as CET" do
      event = described_class.new(starts_at: "2026-01-01 20:00")

      expect(event.starts_at.utc.strftime("%H:%M")).to eq "19:00"
    end
  end

  # WHY: with `.past` and the enum's `.canceled`, asserted as a partition rather than as three lists that happen to look right: every event the group has falls in exactly one of them.
  describe ".current_and_upcoming" do
    it "returns the events that start in the future and the ones already running" do
      create(:event, :from_the_past)
      future_event = create(:event, :from_the_future)
      ongoing_event = create(:event, :ongoing)

      expect(described_class.current_and_upcoming).to contain_exactly(future_event, ongoing_event)
    end

    it "returns an empty array when every event has ended" do
      create(:event, :from_the_past)

      expect(described_class.current_and_upcoming).to be_empty
    end

    it "leaves out a canceled event that has not ended" do
      create(:event, :from_the_future, status: :canceled)

      expect(described_class.current_and_upcoming).to be_empty
    end

    it "leaves no event on no list, and none on two" do
      create(:event, :from_the_past)
      create(:event, :from_the_future)
      create(:event, :ongoing)
      create(:event, :from_the_past, status: :canceled)
      create(:event, :from_the_future, status: :canceled)

      expect(described_class.current_and_upcoming.ids + described_class.past.ids + described_class.canceled.ids).to match_array described_class.ids
    end

    it "returns an event to the list its dates name once it is no longer canceled" do
      ahead = create(:event, :from_the_future, status: :canceled)
      over = create(:event, :from_the_past, status: :canceled)

      ahead.update!(status: :confirmed)
      over.update!(status: :concluded)

      expect(described_class.current_and_upcoming).to contain_exactly(ahead)
      expect(described_class.past).to contain_exactly(over)
    end
  end

  describe ".past" do
    before do
      create(:event, :ongoing)
      create(:event, :from_the_future)
    end


    context "when there are no events that ended" do
      it "returns an empty array" do
        expect(described_class.past).to be_empty
      end
    end

    context "when there are events that have ended" do
      it "returns all of them" do
        past_event = create(:event, :from_the_past)

        expect(described_class.past).to contain_exactly(past_event)
      end
    end

    context "when an event that has ended was canceled" do
      it "leaves it out" do
        create(:event, :from_the_past, status: :canceled)

        expect(described_class.past).to be_empty
      end
    end
  end

  describe ".to_do" do
    # WHY: #462 AC1. An unconfirmed event waits on whoever runs it whatever its dates, and a confirmed one once it has ended; a confirmed one still running or ahead, a concluded one and a canceled one do not.
    it "returns every unconfirmed event and every ended one still confirmed" do
      ended_unconfirmed = create(:event, :from_the_past, status: :unconfirmed)
      ongoing_unconfirmed = create(:event, :ongoing, status: :unconfirmed)
      ahead_unconfirmed = create(:event, :from_the_future, status: :unconfirmed)
      ended_confirmed = create(:event, :from_the_past, status: :confirmed)
      create(:event, :ongoing, status: :confirmed)
      create(:event, :from_the_future, status: :confirmed)
      create(:event, :from_the_past, status: :concluded)
      create(:event, :from_the_past, status: :canceled)

      expect(described_class.to_do).to contain_exactly(ended_unconfirmed, ongoing_unconfirmed, ahead_unconfirmed, ended_confirmed)
    end
  end

  describe ".awaiting_answer_from" do
    let(:member) { create(:member) }

    # WHY: one event per registration status, named for it, so each example lists by hand which of them the member's To do holds.
    def register(timing, status, event_status: :confirmed)
      event = create(:event, timing, group: member.group, name: "#{timing} #{status}", status: :confirmed)
      travel_to(event.starts_at - 1.day) { create(:registration, event:, member:, status:) }
      event.update!(status: event_status)
    end

    def names = described_class.awaiting_answer_from(member).pluck(:name)

    # WHY: GHI-502 N3. The events whose row asks the member a question, held to the same hand-written list as the scope, so the tab and the row cannot drift apart unseen.
    def asked = member.registrations.includes(:event).select { it.response_due? && it.event.open_to_answers? }.map { it.event.name }

    # WHY: GHI-502 AC2. Before an event ends only a question still waiting is due; a held place asks nothing yet and an answer is given.
    it "returns an event that has not ended only where a response was requested" do
      register(:from_the_future, :reserved)
      register(:from_the_future, :response_requested)
      register(:from_the_future, :yes)
      register(:from_the_future, :maybe)
      register(:from_the_future, :no)

      expect([ names, asked ]).to all contain_exactly("from_the_future response_requested")
    end

    # WHY: GHI-502 AC2. An event under way has started but not ended, so a held place still asks nothing; it is the one place a reading of "ended" off the start would differ from the row's.
    it "returns an event under way only where a response was requested" do
      register(:ongoing, :reserved)
      register(:ongoing, :response_requested)

      expect([ names, asked ]).to all contain_exactly("ongoing response_requested")
    end

    # WHY: GHI-502 AC3. Once an event has ended, anyone whose attendance is still unknown is asked "Did you go?", a maybe included.
    it "returns an ended event where the member's attendance is still unknown" do
      register(:from_the_past, :reserved)
      register(:from_the_past, :response_requested)
      register(:from_the_past, :yes)
      register(:from_the_past, :maybe)
      register(:from_the_past, :no)

      expect([ names, asked ]).to all contain_exactly("from_the_past reserved", "from_the_past response_requested", "from_the_past maybe")
    end

    # WHY: GHI-502 AC4. A concluded or canceled event takes no answer, so it waits on nobody.
    it "leaves out a concluded or a canceled event" do
      register(:from_the_past, :maybe, event_status: :concluded)
      register(:from_the_future, :response_requested, event_status: :canceled)
      register(:from_the_past, :reserved, event_status: :canceled)

      expect([ names, asked ]).to all be_empty
    end

    it "leaves out a question put to another member" do
      create(:registration, event: create(:event, :from_the_future, group: member.group), status: :response_requested)

      expect(names).to be_empty
    end
  end

  describe "#ongoing?" do
    it "is true between the event's start and its end" do
      freeze_time do
        expect(build(:event, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)).to be_ongoing
      end
    end

    it "is false before it starts" do
      freeze_time do
        expect(build(:event, starts_at: 1.hour.from_now, ends_at: 2.hours.from_now)).not_to be_ongoing
      end
    end

    it "is false once it has ended" do
      freeze_time do
        expect(build(:event, starts_at: 2.hours.ago, ends_at: 1.hour.ago)).not_to be_ongoing
      end
    end
  end

  describe "#ended?" do
    it "is false while the event runs" do
      freeze_time do
        expect(build(:event, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)).not_to be_ended
      end
    end

    it "is true once its end has passed" do
      freeze_time do
        expect(build(:event, starts_at: 2.hours.ago, ends_at: 1.hour.ago)).to be_ended
      end
    end
  end

  # A question about the status alone: an event that has ended and that nobody has concluded is
  # still worth a roster, so the clock decides the tense of the question rather than whether it is
  # put. `EventsHelper#answer_prompt` carries that half.
  describe "#open_to_answers?" do
    it "is true for a confirmed event still ahead" do
      freeze_time do
        expect(build(:event, status: :confirmed, starts_at: 1.hour.from_now, ends_at: 2.hours.from_now)).to be_open_to_answers
      end
    end

    it "is true for a confirmed event that has ended, since nobody concluded it" do
      freeze_time do
        expect(build(:event, status: :confirmed, starts_at: 2.hours.ago, ends_at: 1.hour.ago)).to be_open_to_answers
      end
    end

    it "is true for an event nobody has confirmed yet" do
      freeze_time do
        expect(build(:event, status: :unconfirmed, starts_at: 1.hour.from_now, ends_at: 2.hours.from_now)).to be_open_to_answers
      end
    end

    it "is false once somebody has declared it over" do
      freeze_time do
        expect(build(:event, status: :concluded, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)).not_to be_open_to_answers
      end
    end

    it "is false for an event that has been called off, however far ahead" do
      freeze_time do
        expect(build(:event, status: :canceled, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)).not_to be_open_to_answers
      end
    end
  end

  # Written out rather than read from `Registration::ANSWERS`, which the method answers with: an example comparing against the constant agrees with whatever it holds.
  describe "#available_registration_answers" do
    it "offers yes, maybe and no until the event ends" do
      freeze_time do
        expect(build(:event, starts_at: 1.hour.ago, ends_at: 1.hour.from_now).available_registration_answers).to eq %w[ yes maybe no ]
      end
    end

    it "offers yes and no once the event has ended" do
      freeze_time do
        expect(build(:event, starts_at: 2.hours.ago, ends_at: 1.hour.ago).available_registration_answers).to eq %w[ yes no ]
      end
    end
  end

  describe "#same_day?" do
    context "when the event starts and ends on the same day" do
      it "returns true" do
        same_day_event = build(:event, starts_at: "2012-12-12 12:00:00", ends_at: "2012-12-12 20:00:00")

        expect(same_day_event).to be_same_day
      end
    end

    context "when the event starts and ends on different days" do
      it "returns false" do
        not_same_day_event = build(:event, starts_at: "2011-11-11 11:00:00", ends_at: "2012-12-12 12:00:00")

        expect(not_same_day_event).not_to be_same_day
      end
    end

    # A summer night from 00:30 to 02:00 is one day to everyone who attends it and two days in UTC,
    # which is the whole of what the application's time zone buys: the instants are given here in
    # UTC so the example asserts the zone the dates are read in rather than the zone they are
    # written with.
    context "when the event starts and ends on one local day that spans two UTC days" do
      it "returns true" do
        overnight_event = build(:event, starts_at: Time.utc(2026, 6, 30, 22, 30), ends_at: Time.utc(2026, 7, 1, 0, 0))

        expect(overnight_event).to be_same_day
      end
    end
  end

  describe "#shift_by(duration)" do
    let(:event) { build(:event) }

    context "when the duration is zero" do
     it "returns the event with all attributes unchanged" do
        original_attributes = event.attributes.deep_dup

        expect(event.shift_by(0).attributes).to eq(original_attributes)
      end
    end

    context "when the duration is positive, e.g., 2 hours" do
      it "returns the event with the start and end shifted forward by 2 hours" do
        expect { event.shift_by(2.hours) }
          .to  change(event, :starts_at).by(2.hours)
          .and change(event, :ends_at).by(2.hours)
      end
    end

    context "when the duration is negative, e.g., -2 hours" do
      it "returns the event with the start and end shifted backward by 2 hours" do
        expect { event.shift_by(-2.hours) }
          .to  change(event, :starts_at).by(-2.hours)
          .and change(event, :ends_at).by(-2.hours)
      end
    end

    context "when the duration is not zero" do
     it "returns the event with all attributes unchanged EXCEPT start and end" do
        original_attributes = event.attributes.except("starts_at", "ends_at").deep_dup

        expect(event.shift_by(1.hour).attributes.except("starts_at", "ends_at")).to eq(original_attributes)
      end
    end
  end

  describe "#answer_counts" do
    it "counts every status, with a zero for the ones nobody holds" do
      event = create(:event)
      create(:registration, event:, member: create(:member, group: event.group), status: :yes)
      create(:registration, event:, member: create(:member, group: event.group), status: :yes)
      create(:registration, event:, member: create(:member, group: event.group), status: :response_requested)
      create(:registration, event:, member: create(:member, group: event.group), status: :reserved)

      expect(event.answer_counts).to eq("response_requested" => 1, "yes" => 2, "maybe" => 0, "no" => 0, "reserved" => 1)
    end

    # The card draws the tags in this order and reads no set of its own, so the order is part of
    # what this method answers.
    it "puts the three answers first, then the unanswered, then the places with no response requested" do
      expect(create(:event).answer_counts.keys).to eq %w[ yes maybe no response_requested reserved ]
    end

    it "counts only reserved places for an event whose registrations are all reserved" do
      event = create(:event)
      create(:registration, event:, member: create(:member, group: event.group), status: :reserved)

      expect(event.answer_counts.reject { |_status, count| count.zero? }).to eq("reserved" => 1)
    end
  end

  describe "#registration_for(member)" do
    it "is the named member's own registration" do
      event = create(:event)
      reader = create(:member, group: event.group)
      create(:registration, event:, member: create(:member, group: event.group))
      own = create(:registration, event:, member: reader)

      expect(event.registration_for(reader)).to eq own
    end

    it "is nil for a member with no registration on the event, and for no member at all" do
      event = create(:event)
      create(:registration, event:, member: create(:member, group: event.group))

      expect(event.registration_for(create(:member, group: event.group))).to be_nil
      expect(event.registration_for(nil)).to be_nil
    end
  end

  describe "#roster" do
    it "lists everyone by name, whatever their status or the case the name was typed in" do
      event = create(:event, starts_at: 1.day.from_now)
      reserved = registration_named("Adam", on: event, status: :reserved)
      coming = registration_named("bea", on: event, status: :yes)
      unsure = registration_named("Carl", on: event, status: :maybe)

      expect(event.roster).to eq [ reserved, coming, unsure ]
    end

    it "lists everyone in the reverse of the order asked for when descending" do
      event = create(:event, starts_at: 1.day.from_now)
      reserved = registration_named("Adam", on: event, status: :reserved)
      coming = registration_named("bea", on: event, status: :yes)
      unsure = registration_named("Carl", on: event, status: :maybe)

      expect(event.roster(descending: true)).to eq [ unsure, coming, reserved ]
      expect(event.roster(order: "status", descending: true)).to eq [ reserved, unsure, coming ]
    end

    # Upcoming, because an event that has ended takes no `maybe` and the factory's date is random.
    it "lists the answers first, then the requested, then the reserved, when ordered by status" do
      event = create(:event, starts_at: 1.day.from_now)
      reserved = registration_named("Adam", on: event, status: :reserved)
      requested = registration_named("Bea", on: event, status: :response_requested)
      declined = registration_named("Carl", on: event, status: :no)
      unsure = registration_named("Dora", on: event, status: :maybe)
      coming = registration_named("Emil", on: event, status: :yes)

      expect(event.roster(order: "status")).to eq [ coming, unsure, declined, requested, reserved ]
    end

    # A name typed in lower case is still the same name to somebody scanning the list for it.
    it "orders the members who share a status by name when ordered by status, whatever case it was typed in" do
      event = create(:event)
      lower = registration_named("bea", on: event, status: :yes)
      upper = registration_named("Carl", on: event, status: :yes)
      first = registration_named("Adam", on: event, status: :yes)

      expect(event.roster(order: "status")).to eq [ first, lower, upper ]
    end

    # WHY: GHI-649 AC1.
    it "places a letter with a diacritic right after its base letter" do
      event = create(:event)
      zuzul = registration_named("Ana", last_name: "Žužul", on: event, status: :reserved)
      saric = registration_named("Ana", last_name: "Šarić", on: event, status: :reserved)
      zoric = registration_named("Ana", last_name: "Zorić", on: event, status: :reserved)
      curic = registration_named("Ana", last_name: "Ćurić", on: event, status: :reserved)
      sabo = registration_named("Ana", last_name: "Sabo", on: event, status: :reserved)
      cacic = registration_named("Ana", last_name: "Čačić", on: event, status: :reserved)
      cvitan = registration_named("Ana", last_name: "Cvitan", on: event, status: :reserved)

      expect(event.roster).to eq [ cvitan, cacic, curic, sabo, saric, zoric, zuzul ]
    end

    # WHY: GHI-649 AC1.
    it "reads dž, lj and nj as single letters, each after the letter that opens it" do
      event = create(:event)
      njegovan = registration_named("Ana", last_name: "Njegovan", on: event, status: :reserved)
      duric = registration_named("Ana", last_name: "Đurić", on: event, status: :reserved)
      ljubic = registration_named("Ana", last_name: "Ljubić", on: event, status: :reserved)
      dzaja = registration_named("Ana", last_name: "Džaja", on: event, status: :reserved)
      novak = registration_named("Ana", last_name: "Novak", on: event, status: :reserved)
      lukic = registration_named("Ana", last_name: "Lukić", on: event, status: :reserved)
      dukic = registration_named("Ana", last_name: "Dukić", on: event, status: :reserved)

      expect(event.roster).to eq [ dukic, dzaja, duric, lukic, ljubic, novak, njegovan ]
    end

    # WHY: GHI-649 AC2.
    it "keeps the alphabetical order within each status when ordered by status" do
      event = create(:event, starts_at: 1.day.from_now)
      dukic = registration_named("Ana", last_name: "Dukić", on: event, status: :yes)
      saric = registration_named("Ana", last_name: "Šarić", on: event, status: :maybe)
      cacic = registration_named("Ana", last_name: "Čačić", on: event, status: :yes)
      tomic = registration_named("Ana", last_name: "Tomić", on: event, status: :maybe)
      cvitan = registration_named("Ana", last_name: "Cvitan", on: event, status: :yes)
      sabo = registration_named("Ana", last_name: "Sabo", on: event, status: :maybe)

      expect(event.roster(order: "status")).to eq [ cvitan, cacic, dukic, sabo, saric, tomic ]
    end

    # WHY: GHI-649 AC3.
    it "reverses the whole alphabetical list when descending, in either order" do
      event = create(:event)
      dukic = registration_named("Ana", last_name: "Dukić", on: event, status: :yes)
      saric = registration_named("Ana", last_name: "Šarić", on: event, status: :no)
      cacic = registration_named("Ana", last_name: "Čačić", on: event, status: :yes)

      expect(event.roster(descending: true)).to eq [ saric, dukic, cacic ]
      expect(event.roster(order: "status", descending: true)).to eq [ saric, dukic, cacic ]
    end

    # The roster reads the name each row draws, so the order is only visible through a named profile.
    def registration_named(first_name, on:, status:, last_name: "Fox")
      user = create(:user, :with_full_profile, first_name:, last_name:)
      create(:registration, event: on, status:, member: create(:member, group: on.group, user:))
    end
  end

  describe "#reserve" do
    it "creates one reserved registration per member" do
      event = create(:event)
      first = create(:member, group: event.group)
      second = create(:member, group: event.group)

      expect { event.reserve([ first, second ]) }.to change(Registration, :count).by(2)
      expect(event.reload.registrations.pluck(:status)).to all eq "reserved"
    end

    # The unique index is what a member already on the list hits, and the transaction is what stops
    # the members before them in the set landing anyway.
    it "creates nobody when one member is already registered" do
      event = create(:event)
      listed = create(:member, group: event.group)
      fresh = create(:member, group: event.group)
      create(:registration, event:, member: listed)

      expect { event.reserve([ fresh, listed ]) }.to raise_error ActiveRecord::RecordNotUnique
      expect(event.reload.registrations.count).to eq 1
    end
  end

  describe "#update_roster" do
    it "reserves the given members and removes the given registrations" do
      event = create(:event)
      leaving = create(:registration, event:, member: create(:member, group: event.group))
      arriving = create(:member, group: event.group)

      event.update_roster(arriving: [ arriving ], leaving: event.registrations.where(id: leaving.id))

      expect(event.registrations.pluck(:member_id)).to eq [ arriving.id ]
      expect(event.registrations.pluck(:status)).to eq [ "reserved" ]
    end

    # All or nothing: a reservation refused by the unique index brings the removal back with it.
    it "removes nobody when a reservation is refused" do
      event = create(:event)
      listed = create(:registration, event:, member: create(:member, group: event.group))
      leaving = create(:registration, event:, member: create(:member, group: event.group))

      expect { event.update_roster(arriving: [ listed.member ], leaving: event.registrations.where(id: leaving.id)) }.to raise_error ActiveRecord::RecordNotUnique
      expect(Registration.exists?(leaving.id)).to be true
    end
  end

  describe "#reserve_all_active_members" do
    it "reserves a place for every active member who has no registration" do
      event = create(:event)
      first = create(:member, :active, group: event.group)
      second = create(:member, :active, group: event.group)

      expect(event.reserve_all_active_members).to eq 3
      expect(event.registrations.reserved.pluck(:member_id)).to contain_exactly(event.creator_id, first.id, second.id)
    end

    it "leaves out paused and inactive members, and other groups' members" do
      event = create(:event)
      create(:member, :paused, group: event.group)
      create(:member, :inactive, group: event.group)
      create(:member)

      event.reserve_all_active_members

      expect(event.registrations.pluck(:member_id)).to eq [ event.creator_id ]
    end

    it "leaves out an invited member" do
      event = create(:event)
      create(:member, :invited, group: event.group)

      event.reserve_all_active_members

      expect(event.registrations.pluck(:member_id)).to eq [ event.creator_id ]
    end

    it "leaves an answer and a question as they were" do
      event = create(:event, status: :confirmed)
      answered = create(:registration, event:, member: event.creator, status: :no)
      requested = create(:registration, event:, member: create(:member, :active, group: event.group), status: :response_requested)

      expect(event.reserve_all_active_members).to eq 0
      expect([ answered.reload.status, requested.reload.status ]).to eq %w[ no response_requested ]
    end
  end

  describe "#fill_list" do
    it "reserves a place and requests nothing when told to reserve" do
      event = create(:event, list_filling: "reserve")

      event.fill_list

      expect(event.registrations.pluck(:status)).to eq %w[ reserved ]
    end

    # WHY: requesting a response moves held places only, so requesting from everyone has to hold their places first. An answer is the member's own, so it stays.
    it "holds a place for everyone and requests their responses, leaving an answer alone" do
      event = create(:event, list_filling: "request")
      answered = create(:registration, event:, member: create(:member, :active, group: event.group), status: :no)

      event.fill_list

      expect(event.registrations.reload.map(&:status)).to contain_exactly("no", "response_requested")
      expect(answered.reload).to be_no
    end

    it "fills nothing with no choice made" do
      event = create(:event)

      event.fill_list

      expect(event.registrations).to be_empty
    end

    it "emails each member whose response it requested, and not one who already answered" do
      event = create(:event, list_filling: "request")
      create(:member, :active, group: event.group)
      create(:registration, event:, member: create(:member, :active, group: event.group), status: :no)

      expect { event.fill_list }.to have_enqueued_mail(RegistrationMailer, :response_requested).exactly(2).times
    end

    # WHY: GHI-642 AC3. The same two places move as with email, the answer stays, and nobody is emailed.
    it "holds a place for everyone and requests their responses without emailing anybody when told not to email" do
      event = create(:event, list_filling: "request")
      create(:member, :active, group: event.group)
      create(:registration, event:, member: create(:member, :active, group: event.group), status: :no)

      expect { event.fill_list(email: false) }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect(event.registrations.reload.map(&:status)).to contain_exactly("no", "response_requested", "response_requested")
    end

    # WHY: GHI-726 AC1, the new event form's half.
    it "records when each request it sends went out" do
      event = create(:event, list_filling: "request")
      create(:member, :active, group: event.group)

      travel_to(Time.zone.parse("2026-11-10 09:00")) { event.fill_list }

      expect(event.registrations.reload.map(&:answer_requested_at)).to eq [ Time.zone.parse("2026-11-10 09:00"), Time.zone.parse("2026-11-10 09:00") ]
    end

    # WHY: the place is held before the transaction, because a mail for a registration the rollback erased cannot be deserialised, and `have_enqueued_mail` then fails to match it, so this would pass whatever was sent.
    it "emails nobody when the save it belongs to rolls back" do
      event = create(:event, list_filling: "request")
      create(:registration, event:, member: event.creator, status: :reserved)

      expect {
        described_class.transaction do
          event.fill_list
          raise ActiveRecord::Rollback
        end
      }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
    end
  end

  describe "#anyone_left_to_reserve?" do
    it "answers true while an active member has no registration" do
      event = create(:event)

      expect(event).to be_anyone_left_to_reserve
    end

    it "answers false once every active member is listed, whoever paused is not" do
      event = create(:event)
      create(:registration, event:, member: event.creator, status: :reserved)
      create(:member, :paused, group: event.group)

      expect(event).not_to be_anyone_left_to_reserve
    end
  end

  describe "#left_to_reserve_count" do
    # WHY: GHI-613 AC2.
    it "counts every active member for an event the new event screen builds, leaving out a paused and an inactive member" do
      source = create(:event)
      create(:member, :active, group: source.group)
      create(:member, :paused, group: source.group)
      create(:member, :inactive, group: source.group)

      expect(source.group.events.new.left_to_reserve_count).to eq 2
    end

    # WHY: GHI-613 AC2.
    it "counts every active member for a copy, whoever is on the copied event's list" do
      source = create(:event)
      create(:registration, event: source, member: create(:member, :active, group: source.group), status: :reserved)
      create(:member, :paused, group: source.group)

      expect(source.duplicate.left_to_reserve_count).to eq 2
    end
  end

  describe "#request_all_responses" do
    it "leaves a member with no registration off the list" do
      event = create(:event)
      create(:registration, event:, member: event.creator, status: :reserved)
      create(:member, :active, group: event.group)

      expect(event.request_all_responses).to eq 1
      expect(event.registrations.pluck(:member_id)).to eq [ event.creator_id ]
    end

    it "moves an active member's held place to response_requested and leaves an answer as it was" do
      event = create(:event, status: :confirmed)
      held = create(:registration, event:, member: event.creator, status: :reserved)
      answered = create(:registration, event:, member: create(:member, group: event.group), status: :no)

      expect(event.request_all_responses).to eq 1
      expect([ held.reload.status, answered.reload.status ]).to eq %w[ response_requested no ]
    end

    it "leaves a paused or inactive member's held place reserved" do
      event = create(:event)
      paused = create(:registration, event:, member: create(:member, :paused, group: event.group), status: :reserved)
      gone = create(:registration, event:, member: create(:member, :inactive, group: event.group), status: :reserved)
      create(:registration, event:, member: event.creator, status: :yes)

      expect(event.request_all_responses).to eq 0
      expect([ paused.reload.status, gone.reload.status ]).to eq %w[ reserved reserved ]
    end

    it "leaves an invited member's held place reserved, and emails them nothing" do
      event = create(:event, status: :confirmed)
      invited = create(:registration, event:, member: create(:member, :invited, group: event.group), status: :reserved)
      create(:registration, event:, member: event.creator, status: :yes)

      expect { event.request_all_responses }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect(invited.reload).to be_reserved
    end

    it "emails each member whose held place moved, once, naming who asked, and nobody else" do
      event = create(:event, status: :confirmed)
      asker = create(:member, group: event.group, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))
      held = create(:registration, event:, member: event.creator, status: :reserved)
      create(:registration, event:, member: create(:member, group: event.group), status: :yes)
      create(:registration, event:, member: create(:member, group: event.group), status: :response_requested)
      create(:registration, event:, member: create(:member, :paused, group: event.group), status: :reserved)
      create(:member, :active, group: event.group)

      expect { event.request_all_responses(by: asker) }.to have_enqueued_job(ActionMailer::MailDeliveryJob).with("RegistrationMailer", "response_requested", "deliver_now", params: { asker_name: "Carla Duke" }, args: [ held ]).once
        .and have_enqueued_mail(RegistrationMailer, :response_requested).once
    end

    # WHY: GHI-642 AC3. The held place moves and the paused member's does not, exactly as with email, and nobody is emailed.
    it "moves the same held places without emailing anybody when told not to email" do
      event = create(:event, status: :confirmed)
      held = create(:registration, event:, member: event.creator, status: :reserved)
      paused = create(:registration, event:, member: create(:member, :paused, group: event.group), status: :reserved)

      expect { expect(event.request_all_responses(email: false)).to eq 1 }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect([ held.reload.status, paused.reload.status ]).to eq %w[ response_requested reserved ]
    end

    # WHY: GHI-726 AC1, the bulk request's half.
    it "records when each member it asks was asked, and no time for a member it leaves alone" do
      event = create(:event, status: :confirmed)
      held = create(:registration, event:, member: event.creator, status: :reserved)
      answered = create(:registration, event:, member: create(:member, group: event.group), status: :yes)

      travel_to(Time.zone.parse("2026-11-10 09:00")) { event.request_all_responses }

      expect([ held.reload.answer_requested_at, answered.reload.answer_requested_at ]).to eq [ Time.zone.parse("2026-11-10 09:00"), nil ]
    end
  end

  describe "#anyone_left_to_request?" do
    it "answers false while an active member merely has no registration" do
      event = create(:event)

      expect(event).not_to be_anyone_left_to_request
    end

    it "answers true while an active member's place is only held" do
      event = create(:event)
      create(:registration, event:, member: event.creator, status: :reserved)

      expect(event).to be_anyone_left_to_request
    end

    it "answers false on a concluded or canceled event, whoever's place is held" do
      concluded = create(:event, status: :concluded)
      canceled = create(:event, status: :canceled)
      create(:registration, event: concluded, member: concluded.creator, status: :reserved)
      create(:registration, event: canceled, member: canceled.creator, status: :reserved)

      expect([ concluded.anyone_left_to_request?, canceled.anyone_left_to_request? ]).to eq [ false, false ]
    end

    it "answers false once every active member's response is requested, whoever else is held" do
      event = create(:event)
      create(:registration, event:, member: event.creator, status: :response_requested)
      create(:registration, event:, member: create(:member, :paused, group: event.group), status: :reserved)

      expect(event).not_to be_anyone_left_to_request
    end
  end

  describe "#left_to_request_count" do
    # WHY: GHI-612 AC2.
    it "counts the active members holding a reserved spot, leaving out a paused member's spot and a requested row" do
      event = create(:event)
      create(:registration, event:, member: event.creator, status: :reserved)
      create(:registration, event:, member: create(:member, :active, group: event.group), status: :reserved)
      create(:registration, event:, member: create(:member, :paused, group: event.group), status: :reserved)
      create(:registration, event:, member: create(:member, :active, group: event.group), status: :response_requested)

      expect(event.left_to_request_count).to eq 2
    end
  end

  describe "#empty_list_to_request?" do
    # WHY: GHI-604 AC1.
    it "answers true on an open event nobody is on, with an active member to ask" do
      event = create(:event)

      expect(event).to be_empty_list_to_request
    end

    # WHY: GHI-604 AC3.
    it "answers false once anyone is on the list, though an active member is still off it" do
      event = create(:event)
      create(:registration, event:, member: event.creator, status: :yes)
      create(:member, :active, group: event.group)

      expect(event).not_to be_empty_list_to_request
    end

    # WHY: GHI-604 N3, a paused member's spot is somebody on the list, though an active member is still left to reserve.
    it "answers false on a list holding only a paused member's spot" do
      event = create(:event)
      create(:registration, event:, member: create(:member, :paused, group: event.group), status: :reserved)

      expect([ event.anyone_left_to_reserve?, event.empty_list_to_request? ]).to eq [ true, false ]
    end

    # WHY: GHI-604 AC3.
    it "answers false on a concluded or canceled event" do
      concluded = create(:event, status: :concluded)
      canceled = create(:event, status: :canceled)

      expect([ concluded.empty_list_to_request?, canceled.empty_list_to_request? ]).to eq [ false, false ]
    end

    # WHY: GHI-604 AC3.
    it "answers false in a group with no active member" do
      group = create(:group)
      event = create(:event, group:, creator: create(:member, :paused, group:))

      expect(event).not_to be_empty_list_to_request
    end
  end

  describe "#duplicate" do
    let(:event)            { create(:event, status: :confirmed) }
    let(:duplicated_event) { event.duplicate }

    it "returns a duplicated event with the default event status" do
      default_event_status = described_class.new.status

      expect(duplicated_event.status).to eq(default_event_status)
    end

    it "keeps a manager who is still active" do
      manager = create(:member, :active)
      source  = create(:event, group: manager.group, manager:)

      expect(source.duplicate.manager).to eq manager
    end

    it "leaves the copy with nobody in charge when the manager is no longer active" do
      manager = create(:member, :paused)
      source  = create(:event, group: manager.group, manager:)

      expect(source.duplicate.manager).to be_nil
    end
  end
end
