require 'rails_helper'

# ## Schema Information
#
# Table name: `members`
#
# ### Columns
#
# Name                        | Type               | Attributes
# --------------------------- | ------------------ | ---------------------------
# **`id`**                    | `integer`          | `not null, primary key`
# **`sort_key`**              | `binary`           |
# **`sort_key_icu_version`**  | `string`           |
# **`status`**                | `integer`          | `not null`
# **`created_at`**            | `datetime`         | `not null`
# **`updated_at`**            | `datetime`         | `not null`
# **`group_id`**              | `integer`          | `not null`
# **`user_id`**               | `integer`          | `not null`
#
# ### Indexes
#
# * `index_members_on_group_id`:
#     * **`group_id`**
# * `index_members_on_sort_key_and_id`:
#     * **`sort_key`**
#     * **`id`**
# * `index_members_on_user_id`:
#     * **`user_id`**
# * `index_members_on_user_id_and_group_id` (_unique_):
#     * **`user_id`**
#     * **`group_id`**
#
# ### Foreign Keys
#
# * `group_id` (_ON DELETE => cascade ON UPDATE => cascade_):
#     * **`group_id => groups.id`**
# * `user_id` (_ON DELETE => cascade ON UPDATE => cascade_):
#     * **`user_id => users.id`**
#
RSpec.describe Member, type: :model do
  describe "(associations)" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:group) }
    it { is_expected.to have_one(:profile).through(:user) }
    it { is_expected.to have_many(:registrations).dependent(:destroy) }
    it { is_expected.to have_many(:roles).dependent(:destroy) }
    it { is_expected.to have_many(:events).through(:registrations) }
    it { is_expected.to have_many(:created_events).class_name("Event").with_foreign_key("creator_id").inverse_of(:creator) }
    it { is_expected.to have_many(:managed_events).class_name("Event").with_foreign_key("manager_id").inverse_of(:manager) }
  end

  describe "(enums)" do
    # WHY: GHI-534 AC1.
    it { is_expected.to define_enum_for(:status).with_values(invited: 3, active: 0, paused: 1, inactive: 2).with_default(:active).validating }
  end

  describe "a member invited before the status took its name" do
    # WHY: GHI-534 AC2. The column stores the integer, so the rows written before the rename read the new name with no migration.
    it "reads as invited from the integer already stored, every status change of theirs included" do
      member = create(:member, :invited)
      described_class.where(id: member.id).update_all(status: 3)
      Member::StatusChange.where(member:).update_all(status: 3)

      expect([ member.reload.status, member.status_changes.map(&:status) ]).to eq [ "invited", [ "invited" ] ]
    end
  end

  describe "#can_manage?" do
    it "answers true for the module a single module role administers" do
      member = create(:member, :events_administrator)

      expect(member.can_manage?(:events)).to be true
    end

    it "answers false for a module no role of the member administers" do
      member = create(:member, :events_administrator)

      expect(member.can_manage?(:polls)).to be false
    end

    it "answers false for the members module when the member administers a different one" do
      member = create(:member, :events_administrator)

      expect(member.can_manage?(:members)).to be false
    end

    it "answers the members module for an owner holding no other role" do
      member = create(:member, :owner)

      expect(member.roles.map(&:name)).to eq [ "owner" ]
      expect(member.can_manage?(:members)).to be true
    end

    it "answers the members module for a members_administrator, and nothing else" do
      member = create(:member, :members_administrator)

      expect(member.can_manage?(:members)).to be true
      expect(member.can_manage?(:events)).to be false
    end

    it "answers nothing for a member holding no role at all" do
      member = create(:member)

      expect(member.can_manage?(:events)).to be false
      expect(member.can_manage?(:members)).to be false
    end

    it "answers a module role the vocabulary has never heard of, so a new one needs no migration" do
      member = create(:member)
      member.roles.build(name: "polls_administrator")

      expect(member.can_manage?(:polls)).to be true
    end
  end

  describe "#owner?" do
    it "answers true for a member holding the owner role" do
      member = create(:member, :owner)

      expect(member.owner?).to be true
    end

    it "answers false for an administrator, who can manage every module and owns nothing" do
      member = create(:member, :administrator)

      expect(member.can_manage?(:members)).to be true
      expect(member.owner?).to be false
    end

    it "answers false for a member holding no role at all" do
      member = create(:member)

      expect(member.owner?).to be false
    end
  end

  # A domain invariant rather than an authorization rule: it holds whoever is asking, the last owner
  # acting on themselves included, which is why no policy states it.
  describe "the last owner" do
    it "cannot be removed from the group" do
      group = create(:group)
      owner = create(:member, :owner, group:)
      create(:member, group:)

      expect(owner.destroy).to be false
      expect(described_class.exists?(owner.id)).to be true
    end

    it "cannot be stripped of the owner role" do
      group = create(:group)
      owner = create(:member, :owner, group:)

      expect { owner.roles = [] }.to raise_error ActiveRecord::RecordNotDestroyed
      expect(owner.reload).to be_owner
    end

    it "can be removed once another member owns the group too" do
      group = create(:group)
      owner = create(:member, :owner, group:)
      create(:member, :owner, group:)

      expect(owner.destroy).to be_truthy
    end

    # The guard runs before `has_many :roles, dependent: :destroy` gets to the roles, which is what
    # `prepend: true` buys: without it the member is asked whether they own the group after their
    # roles have already gone, and the answer is always no.
    it "is asked before the member's roles are destroyed" do
      group = create(:group)
      owner = create(:member, :owner, group:)

      owner.destroy

      expect(owner.reload.roles.map(&:name)).to eq [ "owner" ]
    end

    it "cannot pause themselves, which would lock the group" do
      group = create(:group)
      owner = create(:member, :owner, group:)
      create(:member, group:)

      expect(owner.update(status: :paused)).to be false
      expect(owner.reload).to be_active
    end

    it "cannot be deactivated either" do
      group = create(:group)
      owner = create(:member, :owner, group:)

      expect(owner.update(status: :inactive)).to be false
    end

    it "can step back once another active owner exists" do
      group = create(:group)
      owner = create(:member, :owner, group:)
      create(:member, :owner, group:)

      expect(owner.update(status: :paused)).to be true
    end

    # An owner who is paused is refused every write including the one that would restore them, and
    # an inactive one has left, so neither can be the owner a group is counted as having.
    it "is not replaced by a paused owner when the last active one is removed" do
      group = create(:group)
      owner = create(:member, :owner, group:)
      create(:member, :paused, :owner, group:)

      expect(owner.destroy).to be false
    end

    it "does not stop the group itself being destroyed" do
      group = create(:group)
      create(:member, :owner, group:)

      expect(group.destroy).to be_truthy
      expect(described_class.where(group_id: group.id)).to be_empty
    end
  end

  describe "#role_names" do
    it "lists the roles held in Role::NAMES order, whatever order they were granted in" do
      member = create(:member, roles: [ build(:role, name: "members_administrator"), build(:role, name: "events_administrator") ])

      expect(member.role_names).to eq %w[ events_administrator members_administrator ]
    end
  end

  # WHY: GHI-358 AC1.
  describe "a role another held role implies" do
    it "refuses an owner holding administrator, naming the implied role" do
      member = build(:member, roles: [ build(:role, name: "owner"), build(:role, name: "administrator") ])

      expect(member).not_to be_valid
      expect(member.errors.full_messages).to eq [ "Roles include Administrator, which is already part of the Owner role" ]
    end

    it "refuses an administrator holding a module role, naming the implied role" do
      member = build(:member, roles: [ build(:role, name: "events_administrator"), build(:role, name: "administrator") ])

      expect(member).not_to be_valid
      expect(member.errors.full_messages).to eq [ "Roles include Events administrator, which is already part of the Administrator role" ]
    end

    it "refuses the pair while one of its roles is only marked for destruction, which a save does not remove" do
      administrator = build(:role, name: "administrator")
      member = build(:member, roles: [ build(:role, name: "owner"), administrator ])

      administrator.mark_for_destruction

      expect(member).not_to be_valid
    end

    it "accepts two module roles, neither of which implies the other" do
      member = build(:member, roles: [ build(:role, name: "events_administrator"), build(:role, name: "members_administrator") ])

      expect(member).to be_valid
    end
  end

  describe "#email=" do
    it "creates the user along with the membership when no account holds the address" do
      group = create(:group)

      member = described_class.create!(group:, email: "new.person@example.com", status_updater: create(:member))

      expect(member.user).to eq User.find_by!(email: "new.person@example.com")
    end

    it "takes the existing account when one holds the address, however it is cased" do
      user    = create(:user, email: "known.person@example.com")
      group   = create(:group)
      updater = create(:member)

      expect { described_class.create!(group:, email: " Known.Person@Example.com ", status_updater: updater) }
        .not_to change(User, :count)

      expect(group.members.preloaded.sole.user).to eq user
    end

    it "refuses an address no account could hold, on the email field, creating nobody" do
      member = described_class.new(group: create(:group), email: "not an address")

      expect { member.save }.not_to change(User, :count)

      expect(member.errors[:email]).to eq [ "is invalid" ]
    end

    it "refuses a blank address on the email field" do
      member = described_class.new(group: create(:group), email: "")

      expect(member).not_to be_valid
      expect(member.errors[:email]).to include "can't be blank"
    end

    it "refuses an address that already belongs to a member of the group, whatever their status" do
      existing = create(:member, :inactive)

      member = described_class.new(group: existing.group, email: existing.user.email)

      expect(member).not_to be_valid
      expect(member.errors[:email]).to eq [ "already belongs to a member of this group" ]
    end

    it "accepts an address that belongs to a member of another group" do
      elsewhere = create(:member)

      member = described_class.new(group: create(:group), email: elsewhere.user.email)

      expect(member).to be_valid
    end
  end

  # #91: the unique index refuses a second membership as an exception; this is the same rule as a
  # validation, so every save meets it, not only the new member form.
  describe "one membership per user in a group" do
    it "refuses moving an existing membership onto a user the group already holds" do
      group  = create(:group)
      held   = create(:member, group:)
      member = create(:member, group:)

      member.user = held.user

      expect(member).not_to be_valid
      expect(member.errors[:email]).to eq [ "already belongs to a member of this group" ]
    end

    it "lets an existing membership save without counting itself as a duplicate" do
      member = create(:member, :active)

      expect(member.update(status: :paused)).to be true
    end
  end

  describe "the invited status" do
    it "is where a membership may start" do
      member = build(:member, :invited)

      expect(member.save).to be true
    end

    it "refuses an update that moves a member into it" do
      member = create(:member, :active)

      expect(member.update(status: :invited)).to be false
      expect(member.errors[:status]).to eq [ "cannot be changed to invited" ]
    end

    it "is left for paused when a manager pauses the invited member (#586 AC2)" do
      owner  = create(:member, :active, :owner)
      member = create(:member, :invited, group: owner.group)

      member.change_status(:paused, updater: owner)

      expect(member.reload.status).to eq "paused"
    end

    # WHY: #586 RF1, an invitee who never joined has nothing to leave; the three columns remove them instead.
    it "is never left for inactive" do
      owner  = create(:member, :active, :owner)
      member = create(:member, :invited, group: owner.group)

      expect(member.change_status(:inactive, updater: owner)).to be false
      expect(member.reload.status).to eq "invited"
    end
  end

  describe "status changes" do
    def history(member) = member.status_changes.order(:starts_on).pluck(:starts_on, :status, :updater_id)

    def on(year, month, day) = travel_to(Time.zone.local(year, month, day, 12))

    before { on(2026, 11, 2) }

    let!(:owner)  { create(:member, :active, :owner) }
    let!(:member) { create(:member, :active, group: owner.group) }

    it "records the new status, the day it starts on and the member who made it (#126 AC1)" do
      on(2026, 11, 9)
      member.change_status(:paused, starts_on: Date.new(2026, 11, 5), updater: owner)

      expect(history(member)).to eq [ [ Date.new(2026, 11, 2), "active", member.id ], [ Date.new(2026, 11, 5), "paused", owner.id ] ]
    end

    it "keeps the member's status the status of their latest change (#126 AC2)" do
      on(2026, 11, 9)
      member.change_status(:paused, starts_on: Date.new(2026, 11, 5), updater: owner)
      member.change_status(:inactive, starts_on: Date.new(2026, 11, 7), updater: owner)

      expect([ member.reload.status, history(member).last[1] ]).to eq %w[ inactive inactive ]
    end

    it "starts a change today when no start date is given (#126 AC4)" do
      on(2026, 11, 9)
      member.change_status(:paused, updater: owner)

      expect(history(member).last).to eq [ Date.new(2026, 11, 9), "paused", owner.id ]
    end

    it "starts a change given no date today, even when the change before it on the same record was backdated (#126 AC4)" do
      on(2026, 11, 9)
      member.change_status(:paused, starts_on: Date.new(2026, 11, 5), updater: owner)
      member.change_status(:inactive, updater: owner)

      expect(history(member).last(2)).to eq [ [ Date.new(2026, 11, 5), "paused", owner.id ], [ Date.new(2026, 11, 9), "inactive", owner.id ] ]
    end

    it "refuses a start date after today, recording nothing (#126 AC5)" do
      on(2026, 11, 9)
      expect(member.change_status(:paused, starts_on: Date.new(2026, 11, 10), updater: owner)).to be false

      expect(member.errors[:status_starts_on]).to eq [ "cannot be after today" ]
      expect([ member.reload.status, history(member).size ]).to eq [ "active", 1 ]
    end

    it "folds a change on the latest change's day into that change (#126 AC6)" do
      other = create(:member, :active, :administrator, group: owner.group)

      on(2026, 11, 9)
      member.change_status(:paused, updater: owner)
      member.change_status(:inactive, updater: other)

      expect(history(member)).to eq [ [ Date.new(2026, 11, 2), "active", member.id ], [ Date.new(2026, 11, 9), "inactive", other.id ] ]
    end

    it "drops a folded change that repeats the change before it, so the earlier one stands" do
      on(2026, 11, 9)
      member.change_status(:paused, starts_on: Date.new(2026, 11, 3), updater: owner)
      member.change_status(:active, updater: owner)
      member.change_status(:paused, updater: owner)

      expect([ member.reload.status, history(member) ]).to eq [ "paused", [ [ Date.new(2026, 11, 2), "active", member.id ], [ Date.new(2026, 11, 3), "paused", owner.id ] ] ]
    end

    it "records no change when a member is saved with the status they have (#126 AC7)" do
      on(2026, 11, 9)
      member.update!(roles: [ Role.new(name: "administrator") ])

      expect(member.change_status(:active, updater: owner)).to be true
      expect(history(member)).to eq [ [ Date.new(2026, 11, 2), "active", member.id ] ]
    end

    it "still refuses pausing the group's last active owner, recording nothing (#126 AC10)" do
      on(2026, 11, 9)
      expect(owner.change_status(:paused, updater: owner)).to be false

      expect(owner.errors[:status]).to eq [ "cannot leave the group without an active owner" ]
      expect([ owner.reload.status, history(owner).size ]).to eq [ "active", 1 ]
    end

    it "refuses a start date before the latest change's, recording nothing (#126 AC12)" do
      on(2026, 11, 9)
      member.change_status(:paused, starts_on: Date.new(2026, 11, 5), updater: owner)

      expect(member.change_status(:active, starts_on: Date.new(2026, 11, 4), updater: owner)).to be false

      expect(member.errors[:status_starts_on]).to eq [ "cannot be before 5 Nov 2026, when the current status started" ]
      expect([ member.reload.status, history(member).size ]).to eq [ "paused", 2 ]
    end

    context "when the member leaves active" do
      def event_ending_at(year, month, day, hour, minute = 0, status: :confirmed)
        ends_at = Time.zone.local(year, month, day, hour, minute)
        create(:event, group: owner.group, starts_at: ends_at - 1.hour, ends_at:, status:)
      end

      it "removes every registration of a paused member, answered or not, on every event that has not ended (#330 AC1)" do
        on(2026, 11, 9)
        upcoming = event_ending_at(2026, 11, 12, 19)
        create(:registration, member:, event: upcoming, answer: :yes)
        create(:registration, member:, event: event_ending_at(2026, 11, 14, 19, status: :unconfirmed), answer: :unanswered)
        create(:registration, member:, event: event_ending_at(2026, 11, 9, 12, 30), answer: :maybe)
        kept = create(:registration, member: owner, event: upcoming, answer: :yes)

        member.change_status(:paused, updater: owner)

        expect(Registration.where(member: [ member, owner ])).to contain_exactly(kept)
      end

      it "removes every registration of a deactivated member on every event that has not ended (#330 AC2)" do
        on(2026, 11, 9)
        create(:registration, member:, event: event_ending_at(2026, 11, 12, 19), answer: :yes)
        create(:registration, member:, event: event_ending_at(2026, 11, 14, 19), answer: :unanswered)

        member.change_status(:inactive, updater: owner)

        expect(Registration.where(member:)).to be_empty
      end

      it "keeps the registrations of a member deactivated from paused, who is not leaving active (#330 AC2)" do
        paused = create(:member, :paused, group: owner.group)
        on(2026, 11, 9)
        registration = create(:registration, member: paused, event: event_ending_at(2026, 11, 12, 19), answer: :yes)

        paused.change_status(:inactive, updater: owner)

        expect(Registration.where(member: paused)).to contain_exactly(registration)
      end

      # WHY: GHI-729 AC10. Asked or not, an unanswered registration goes.
      it "removes the unanswered registrations on events that have ended since the start date and still take answers (#330 AC9)" do
        create(:registration, member:, event: event_ending_at(2026, 11, 6, 19), answer: :unanswered)
        create(:registration, member:, event: event_ending_at(2026, 11, 7, 19, status: :unconfirmed), answer: :unanswered, answer_requested_at: Time.current)

        on(2026, 11, 9)
        member.change_status(:paused, starts_on: Date.new(2026, 11, 5), updater: owner)

        expect(Registration.where(member:)).to be_empty
      end

      it "keeps the answers on events that have ended since the start date and still take answers (#330 AC9)" do
        answers = [
          create(:registration, member:, event: event_ending_at(2026, 11, 6, 19), answer: :yes),
          create(:registration, member:, event: event_ending_at(2026, 11, 7, 19, status: :unconfirmed), answer: :maybe),
          create(:registration, member:, event: event_ending_at(2026, 11, 8, 19), answer: :no)
        ]

        on(2026, 11, 9)
        member.change_status(:paused, starts_on: Date.new(2026, 11, 5), updater: owner)

        expect(Registration.where(member:)).to match_array(answers)
      end

      it "keeps every registration on concluded and canceled events, whether or not they have ended (#330 AC10)" do
        canceled = event_ending_at(2026, 11, 12, 19)
        on_canceled = create(:registration, member:, event: canceled, answer: :yes)
        canceled.update!(status: :canceled)
        on_concluded = create(:registration, member:, event: event_ending_at(2026, 11, 6, 19, status: :concluded), answer: :unanswered)

        on(2026, 11, 9)
        member.change_status(:paused, starts_on: Date.new(2026, 11, 5), updater: owner)

        expect(Registration.where(member:)).to contain_exactly(on_canceled, on_concluded)
      end

      it "keeps every registration on events that ended before the start date (#330 AC10)" do
        before_the_start = create(:registration, member:, event: event_ending_at(2026, 11, 4, 19), answer: :unanswered)

        on(2026, 11, 9)
        member.change_status(:paused, starts_on: Date.new(2026, 11, 5), updater: owner)

        expect(Registration.where(member:)).to contain_exactly(before_the_start)
      end

      it "reads the start date as the start of its day in the app's zone" do
        create(:registration, member:, event: event_ending_at(2026, 11, 5, 0, 30), answer: :unanswered)
        day_before = create(:registration, member:, event: event_ending_at(2026, 11, 4, 23, 30), answer: :unanswered)

        on(2026, 11, 9)
        member.change_status(:paused, starts_on: Date.new(2026, 11, 5), updater: owner)

        expect(Registration.where(member:)).to contain_exactly(day_before)
      end

      it "creates no registration when the member returns to active (#330 AC5)" do
        create(:registration, member:, event: event_ending_at(2026, 11, 12, 19), answer: :yes)
        on(2026, 11, 5)
        member.change_status(:paused, updater: owner)

        on(2026, 11, 9)
        member.change_status(:active, updater: owner)

        expect(Registration.where(member:)).to be_empty
      end

      it "removes nothing when the change is refused, as pausing the group's last active owner is (#330 AC6)" do
        on(2026, 11, 9)
        registration = create(:registration, member: owner, event: event_ending_at(2026, 11, 12, 19), answer: :yes)

        expect(owner.change_status(:paused, updater: owner)).to be false
        expect(Registration.exists?(registration.id)).to be true
      end

      it "removes nothing when the start date is after today (#330 AC6)" do
        on(2026, 11, 9)
        registration = create(:registration, member:, event: event_ending_at(2026, 11, 12, 19), answer: :yes)

        expect(member.change_status(:paused, starts_on: Date.new(2026, 11, 10), updater: owner)).to be false
        expect(Registration.exists?(registration.id)).to be true
      end

      it "removes nothing for a blank start date, refusing it on the start date (#330 AC6)" do
        on(2026, 11, 9)
        registration = create(:registration, member:, event: event_ending_at(2026, 11, 12, 19), answer: :yes)

        expect(member.change_status(:paused, starts_on: nil, updater: owner)).to be false
        expect(member.errors[:status_starts_on]).to eq [ "can't be blank" ]
        expect(Registration.exists?(registration.id)).to be true
      end
    end
  end

  it { is_expected.to delegate_method(:full_name).to(:profile) }
  it { is_expected.to delegate_method(:short_name).to(:profile) }
  it { is_expected.to delegate_method(:initials).to(:profile) }
  it { is_expected.to delegate_method(:mobile_phone).to(:profile) }

  describe "#full_name" do
    it "answers the name read from the email for a fresh signup whose profile has no name yet" do
      member = create(:member, user: create(:user, :not_set_up, email: "fresh.signup@example.com"))

      expect(member.full_name).to eq "Fresh Signup"
    end
  end

  # WHY: GHI-601 AC3 lists a person's groups longest membership first, a membership's length starting with its first active period.
  describe ".longest_first" do
    it "orders members by the day their first active period started, earliest first" do
      recent = create(:member, :active, status_starts_on: Date.new(2026, 10, 1))
      oldest = create(:member, :active, status_starts_on: Date.new(2025, 3, 1))

      expect(described_class.where(id: [ recent, oldest ]).longest_first).to eq [ oldest, recent ]
    end

    it "keeps a member who came back after a pause at their first start" do
      steady   = create(:member, :active, status_starts_on: Date.new(2026, 6, 1))
      returned = create(:member, :active, status_starts_on: Date.new(2025, 3, 1))
      returned.change_status(:paused, starts_on: Date.new(2025, 9, 1), updater: returned)
      returned.change_status(:active, starts_on: Date.new(2026, 10, 1), updater: returned)

      expect(described_class.where(id: [ steady, returned ]).longest_first).to eq [ returned, steady ]
    end

    it "orders members who started on the same day by the order they were added" do
      first  = create(:member, :active, status_starts_on: Date.new(2026, 6, 1))
      second = create(:member, :active, status_starts_on: Date.new(2026, 6, 1))

      expect(described_class.where(id: [ second, first ]).longest_first).to eq [ first, second ]
    end
  end

  describe ".alphabetically" do
    # WHY: GHI-614 AC1.
    it "places a letter with a diacritic right after its base letter" do
      group = create(:group)
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Žužul"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Šarić"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Zorić"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Ćurić"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Sabo"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Čačić"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Cvitan"))

      names = described_class.where(group:).alphabetically.preloaded.map(&:full_name)

      expect(names).to eq [ "Ana Cvitan", "Ana Čačić", "Ana Ćurić", "Ana Sabo", "Ana Šarić", "Ana Zorić", "Ana Žužul" ]
    end

    # WHY: GHI-614 AC1.
    it "reads dž, lj and nj as single letters, each after the letter that opens it" do
      group = create(:group)
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Njegovan"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Đurić"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Ljubić"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Džaja"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Novak"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Lukić"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Dukić"))

      names = described_class.where(group:).alphabetically.preloaded.map(&:full_name)

      expect(names).to eq [ "Ana Dukić", "Ana Džaja", "Ana Đurić", "Ana Lukić", "Ana Ljubić", "Ana Novak", "Ana Njegovan" ]
    end

    # WHY: GHI-614 AC2.
    it "keeps the upper and lower case of one name together" do
      group = create(:group)
      create(:member, group:, user: create(:user, first_name: "Ivo", last_name: "Cerić"))
      create(:member, group:, user: create(:user, first_name: "Ivo", last_name: "Babić"))
      create(:member, group:, user: create(:user, first_name: "Ivo", last_name: "Adamić"))
      create(:member, group:, user: create(:user, first_name: "Ivo", last_name: "babić"))

      names = described_class.where(group:).alphabetically.preloaded.map(&:full_name)

      expect(names).to eq [ "Ivo Adamić", "Ivo babić", "Ivo Babić", "Ivo Cerić" ]
    end

    # WHY: GHI-614 AC2.
    it "places a member whose profile has no name by the name read from their address" do
      group = create(:group)
      create(:member, group:, user: create(:user, first_name: "Petra", last_name: "Novak"))
      create(:member, group:, user: create(:user, :not_set_up, email: "marko.horvat@example.com"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Zorić"))

      names = described_class.where(group:).alphabetically.preloaded.map(&:full_name)

      expect(names).to eq [ "Ana Zorić", "Marko Horvat", "Petra Novak" ]
    end

    # WHY: GHI-614 AC5.
    it "orders in SQL by the key and then the id, so a walk on from any member by that pair goes on in the same order" do
      group  = create(:group)
      zoran  = create(:member, group:, user: create(:user, first_name: "Zoran", last_name: "Cerić"))
      first  = create(:member, group:, user: create(:user, first_name: "Ivo", last_name: "Babić"))
      second = create(:member, group:, user: create(:user, first_name: "Ivo", last_name: "Babić"))
      ana    = create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Horvat"))
      members = described_class.where(group:).alphabetically

      walk = members.where("(sort_key, id) > (SELECT sort_key, id FROM members WHERE id = ?)", first.id)

      expect(members).to eq [ ana, first, second, zoran ]
      expect(walk).to eq [ second, zoran ]
    end
  end
end
