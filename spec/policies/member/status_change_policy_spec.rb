require "rails_helper"

# One example per marked cell of the two members rows docs/AUTHORIZATION.md gives the history, asserted column by column rather than through `can_manage?`, so a change to what that predicate answers fails here.
RSpec.describe Member::StatusChangePolicy, type: :policy do
  # WHY: GHI-477 AC2.
  describe_rule :index? do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { Member::StatusChange.new(member: create(:member, group:)) }
    let(:context) { { user: actor.user } }

    failed "for a member holding no role, who may not see who paused whom"

    succeed "for an owner" do
      let(:actor) { create(:member, :owner, group:) }
    end

    succeed "for an administrator" do
      let(:actor) { create(:member, :administrator, group:) }
    end

    succeed "for a members administrator" do
      let(:actor) { create(:member, :members_administrator, group:) }
    end

    failed "for an events administrator, whose column the row leaves blank" do
      let(:actor) { create(:member, :events_administrator, group:) }
    end

    succeed "for a paused members administrator, because seeing the history is a read" do
      let(:actor) { create(:member, :paused, :members_administrator, group:) }
    end
  end

  # WHY: GHI-477 AC12.
  describe_rule :update? do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { create(:member, group:).status_changes.sole }
    let(:context) { { user: actor.user } }

    failed "for a member holding no role, who may not change a status"

    succeed "for an owner" do
      let(:actor) { create(:member, :owner, group:) }
    end

    succeed "for an administrator" do
      let(:actor) { create(:member, :administrator, group:) }
    end

    succeed "for a members administrator" do
      let(:actor) { create(:member, :members_administrator, group:) }
    end

    failed "for an events administrator" do
      let(:actor) { create(:member, :events_administrator, group:) }
    end

    failed "for a paused members administrator, because changing a status is a write" do
      let(:actor) { create(:member, :paused, :members_administrator, group:) }
    end
  end

  # WHY: GHI-477 AC12.
  describe_rule :create? do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { create(:member, group:).status_changes.new }
    let(:context) { { user: actor.user } }

    failed "for a member holding no role"

    succeed "for a members administrator" do
      let(:actor) { create(:member, :members_administrator, group:) }
    end

    failed "for an events administrator" do
      let(:actor) { create(:member, :events_administrator, group:) }
    end
  end

  # WHY: GHI-477 AC12.
  describe_rule :destroy? do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { create(:member, group:).status_changes.sole }
    let(:context) { { user: actor.user } }

    failed "for a member holding no role"

    succeed "for a members administrator" do
      let(:actor) { create(:member, :members_administrator, group:) }
    end

    failed "for an events administrator" do
      let(:actor) { create(:member, :events_administrator, group:) }
    end
  end

  describe "an invited member's history" do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { create(:member, :invited, group:).status_changes.sole }
    let(:context) { { user: actor.user } }

    # WHY: GHI-477 AC2.
    describe_rule :index? do
      failed "for a member holding no role"

      succeed "for a members administrator, who sees the invitee" do
        let(:actor) { create(:member, :members_administrator, group:) }
      end
    end

    # WHY: #586 AC2 and AC5, the columns that see an invitee setting their status before their Join, and nobody else.
    describe_rule :create? do
      let(:record) { Member::StatusChange.new(member: create(:member, :invited, group:)) }

      failed "for a member holding no role, to whom the invitee does not exist"

      succeed "for an owner" do
        let(:actor) { create(:member, :owner, group:) }
      end

      succeed "for an administrator" do
        let(:actor) { create(:member, :administrator, group:) }
      end

      succeed "for a members administrator" do
        let(:actor) { create(:member, :members_administrator, group:) }
      end

      failed "for an events administrator, to whom the invitee does not exist" do
        let(:actor) { create(:member, :events_administrator, group:) }
      end

      failed "for a paused members administrator, because adding a change is a write" do
        let(:actor) { create(:member, :paused, :members_administrator, group:) }
      end
    end

    # WHY: #586 AC2.
    describe_rule :update? do
      succeed "for an owner" do
        let(:actor) { create(:member, :owner, group:) }
      end
    end
  end
end
