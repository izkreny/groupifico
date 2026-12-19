require "rails_helper"

RSpec.describe Member::StatusChange, type: :model do
  describe "(associations)" do
    it { is_expected.to belong_to(:member) }
    it { is_expected.to belong_to(:updater).class_name("Member").required }
  end

  describe "(enums)" do
    # WHY: GHI-534 AC1.
    it { is_expected.to define_enum_for(:status).with_values(invited: 3, active: 0, paused: 1, inactive: 2).validating }
  end

  describe "a removed updater" do
    it "keeps the changes they made for others, with no member recorded as making them (#126 AC11)" do
      updater = create(:member, :active)
      member  = create(:member, :active, group: updater.group)
      change  = described_class.create!(member:, status: :paused, starts_on: Date.new(2026, 11, 2), updater:)

      updater.destroy!

      expect(change.reload).to have_attributes(status: "paused", starts_on: Date.new(2026, 11, 2), updater_id: nil)
    end
  end

  describe "the history's writes" do
    def history(member) = member.status_changes.order(:starts_on).pluck(:starts_on, :status)

    def on(year, month, day) = travel_to(Time.zone.local(year, month, day, 12))

    def change_on(member, day) = member.status_changes.find_by!(starts_on: day)

    def upcoming_registration(member)
      event = create(:event, group: member.group, starts_at: Time.zone.local(2026, 12, 5, 19), ends_at: Time.zone.local(2026, 12, 5, 21))
      create(:registration, member:, event:, status: :yes)
    end

    # Active from 2 Jan, paused from 1 Jun and active again from 14 Sep 2026, written as it happened, with today 28 Nov 2026.
    def three_periods(member)
      member.change_status(:paused, starts_on: Date.new(2026, 6, 1), updater: owner)
      member.change_status(:active, starts_on: Date.new(2026, 9, 14), updater: owner)
    end

    let!(:owner) do
      on(2026, 1, 2)
      create(:member, :active, :owner)
    end
    let!(:member) do
      on(2026, 1, 2)
      create(:member, :active, group: owner.group)
    end

    before { on(2026, 11, 28) }

    # WHY: GHI-477 AC3.
    it "puts a change added with an earlier start date between its neighbours, leaving the current status as it was" do
      three_periods(member)

      expect(member.status_changes.new(status: :inactive, starts_on: Date.new(2026, 3, 1)).add(updater: owner)).to be true

      expect(history(member)).to eq [ [ Date.new(2026, 1, 2), "active" ], [ Date.new(2026, 3, 1), "inactive" ], [ Date.new(2026, 6, 1), "paused" ], [ Date.new(2026, 9, 14), "active" ] ]
      expect(member.reload.status).to eq "active"
    end

    # WHY: GHI-477 AC4.
    it "refuses an edited start date that is not strictly between its neighbours', naming both bounds" do
      three_periods(member)
      change = change_on(member, Date.new(2026, 6, 1))

      expect(change.revise(starts_on: Date.new(2026, 9, 14), updater: owner)).to be false

      expect(change.errors[:starts_on]).to eq [ "must be between 3 Jan 2026 and 13 Sep 2026" ]
      expect(history(member).map(&:first)).to eq [ Date.new(2026, 1, 2), Date.new(2026, 6, 1), Date.new(2026, 9, 14) ]
    end

    # WHY: GHI-477 AC4.
    it "refuses moving the latest change to the day of the change before it" do
      three_periods(member)

      change = change_on(member, Date.new(2026, 9, 14))

      expect(change.revise(starts_on: Date.new(2026, 6, 1), updater: owner)).to be false
      expect(change.errors[:starts_on]).to eq [ "must be after 1 Jun 2026" ]
    end

    # WHY: GHI-477 AC5.
    it "refuses a start date after today, on an added change and an edited one alike" do
      added   = member.status_changes.new(status: :paused, starts_on: Date.new(2026, 11, 29))
      revised = change_on(member, Date.new(2026, 1, 2))

      expect([ added.add(updater: owner), revised.revise(starts_on: Date.new(2026, 11, 29), updater: owner) ]).to eq [ false, false ]
      expect([ added.errors[:starts_on], revised.errors[:starts_on] ]).to eq [ [ "cannot be after today" ], [ "cannot be after today" ] ]
      expect(history(member)).to eq [ [ Date.new(2026, 1, 2), "active" ] ]
    end

    # WHY: GHI-477 AC5.
    it "updates the status of the change already on the day an added change starts on" do
      three_periods(member)

      member.status_changes.new(status: :inactive, starts_on: Date.new(2026, 6, 1)).add(updater: owner)

      expect(history(member)).to eq [ [ Date.new(2026, 1, 2), "active" ], [ Date.new(2026, 6, 1), "inactive" ], [ Date.new(2026, 9, 14), "active" ] ]
    end

    # WHY: GHI-477 AC6.
    it "merges the periods either side of a removed change that share a status, keeping the earlier start date" do
      three_periods(member)

      expect(change_on(member, Date.new(2026, 6, 1)).remove(updater: owner)).to be true

      expect(history(member)).to eq [ [ Date.new(2026, 1, 2), "active" ] ]
    end

    # WHY: GHI-477 AC6.
    it "merges a change edited to its neighbour's status into the earlier of the two" do
      three_periods(member)

      change_on(member, Date.new(2026, 6, 1)).revise(status: :active, updater: owner)

      expect(history(member)).to eq [ [ Date.new(2026, 1, 2), "active" ] ]
    end

    # WHY: GHI-477 AC7.
    it "refuses removing the member's only change" do
      change = change_on(member, Date.new(2026, 1, 2))

      expect([ change.removable?, change.remove(updater: owner) ]).to eq [ false, false ]
      expect(change.errors[:base]).to eq [ "This is the member's only change, so it cannot be removed." ]
      expect(history(member)).to eq [ [ Date.new(2026, 1, 2), "active" ] ]
    end

    # WHY: GHI-477 AC8.
    it "touches no registration when a change added, edited or removed leaves the current status as it was" do
      three_periods(member)
      registration = upcoming_registration(member)

      member.status_changes.new(status: :inactive, starts_on: Date.new(2026, 3, 1)).add(updater: owner)
      change_on(member, Date.new(2026, 3, 1)).revise(starts_on: Date.new(2026, 3, 2), updater: owner)
      change_on(member, Date.new(2026, 3, 2)).remove(updater: owner)

      expect(history(member)).to eq [ [ Date.new(2026, 1, 2), "active" ], [ Date.new(2026, 6, 1), "paused" ], [ Date.new(2026, 9, 14), "active" ] ]
      expect([ member.reload.status, Registration.where(member:) ]).to eq [ "active", [ registration ] ]
    end

    # WHY: GHI-477 AC9.
    it "runs the transition when an added change becomes the latest" do
      upcoming_registration(member)

      member.status_changes.new(status: :paused, starts_on: Date.new(2026, 11, 20)).add(updater: owner)

      expect([ member.reload.status, Registration.where(member:).count ]).to eq [ "paused", 0 ]
      expect(history(member)).to eq [ [ Date.new(2026, 1, 2), "active" ], [ Date.new(2026, 11, 20), "paused" ] ]
    end

    # WHY: GHI-477 AC9.
    it "runs the transition when the latest change's status is edited, recording no second change" do
      three_periods(member)
      upcoming_registration(member)

      change_on(member, Date.new(2026, 9, 14)).revise(status: :inactive, starts_on: Date.new(2026, 9, 15), updater: owner)

      expect([ member.reload.status, Registration.where(member:).count ]).to eq [ "inactive", 0 ]
      expect(history(member)).to eq [ [ Date.new(2026, 1, 2), "active" ], [ Date.new(2026, 6, 1), "paused" ], [ Date.new(2026, 9, 15), "inactive" ] ]
    end

    # WHY: GHI-477 AC9.
    it "runs the transition back to the change before a removed latest one, which keeps whoever wrote it" do
      three_periods(member)
      upcoming_registration(member)

      change_on(member, Date.new(2026, 9, 14)).remove(updater: member)

      expect([ member.reload.status, Registration.where(member:).count ]).to eq [ "paused", 0 ]
      expect(member.status_changes.order(:starts_on).pluck(:starts_on, :updater_id)).to eq [ [ Date.new(2026, 1, 2), member.id ], [ Date.new(2026, 6, 1), owner.id ] ]
    end

    # WHY: GHI-477 AC10.
    it "records the editing member as the one who made an edited change" do
      three_periods(member)
      editor = create(:member, :active, :members_administrator, group: owner.group)

      change_on(member, Date.new(2026, 6, 1)).revise(starts_on: Date.new(2026, 6, 2), updater: editor)

      expect(change_on(member, Date.new(2026, 6, 2)).updater_id).to eq editor.id
    end

    # WHY: GHI-477 AC11.
    it "refuses removing the latest change of the group's last active owner when it leaves them paused, changing nothing" do
      co_owner = create(:member, :active, :owner, group: owner.group)
      three_periods(owner)
      co_owner.roles.sole.destroy!
      change = change_on(owner, Date.new(2026, 9, 14))

      expect(change.remove(updater: owner)).to be false

      expect(change.errors[:status]).to eq [ "cannot leave the group without an active owner" ]
      expect([ owner.reload.status, history(owner).size ]).to eq [ "active", 3 ]
    end

    # WHY: GHI-477 AC11.
    it "refuses editing the last active owner's latest change to paused, changing nothing" do
      change = change_on(owner, Date.new(2026, 1, 2))

      expect(change.revise(status: :paused, starts_on: Date.new(2026, 1, 3), updater: owner)).to be false

      expect([ owner.reload.status, history(owner) ]).to eq [ "active", [ [ Date.new(2026, 1, 2), "active" ] ] ]
    end

    # WHY: GHI-477 AC11.
    it "refuses adding a change that would pause the last active owner, changing nothing" do
      change = owner.status_changes.new(status: :paused, starts_on: Date.new(2026, 11, 20))

      expect(change.add(updater: owner)).to be false

      expect(change.errors[:status]).to eq [ "cannot leave the group without an active owner" ]
      expect([ owner.reload.status, history(owner) ]).to eq [ "active", [ [ Date.new(2026, 1, 2), "active" ] ] ]
    end

    # WHY: paused straight from the invitation, since joining takes the invitation's change over and leaves nothing before it.
    it "refuses removing the latest change when the one before it is the invitation, since nobody goes back to invited" do
      on(2026, 3, 1)
      invitee = create(:member, :invited, group: owner.group)
      on(2026, 3, 4)
      invitee.change_status(:paused, updater: owner)
      change = change_on(invitee, Date.new(2026, 3, 4))

      expect([ change.removable?, change.remove(updater: owner) ]).to eq [ false, false ]
      expect(invitee.reload.status).to eq "paused"
    end

    # WHY: #586 AC2, the invitation's own day being the date the form starts an added change on.
    it "turns the invitation's day into a change added on it, so nothing of the invitation is left" do
      on(2026, 3, 1)
      invitee = create(:member, :invited, group: owner.group)

      invitee.status_changes.new(status: :paused, starts_on: Date.new(2026, 3, 1)).add(updater: owner)

      expect([ invitee.reload.status, history(invitee) ]).to eq [ "paused", [ [ Date.new(2026, 3, 1), "paused" ] ] ]
    end

    # WHY: GHI-477 RF1; the history opens on the member's first change, whose own date moves by editing it.
    it "refuses adding a change before the member's first one, changing nothing" do
      added = member.status_changes.new(status: :paused, starts_on: Date.new(2026, 1, 1))

      expect(added.add(updater: owner)).to be false

      expect(added.errors[:starts_on]).to eq [ "cannot be before 2 Jan 2026, when the history starts" ]
      expect([ member.reload.status, history(member) ]).to eq [ "active", [ [ Date.new(2026, 1, 2), "active" ] ] ]
    end

    it "refuses adding a change into invited" do
      added = member.status_changes.new(status: :invited, starts_on: Date.new(2026, 3, 1))

      expect(added.add(updater: owner)).to be false
      expect(added.errors[:status]).to eq [ "cannot be changed to invited" ]
    end
  end
end
