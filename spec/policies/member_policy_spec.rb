require 'rails_helper'

# A `relation_scope` is not a rule, so the membership pre-checks never run for it. Every scope on
# this branch read `user.groups` - every group ever joined - and a member who has gone inactive
# has left, so the list leaked what the detail page refused.
#
# Tested here rather than through the router, deliberately. The nested controllers call
# `authorize! @group` before their `index`, so an inactive member is refused by the group check
# before the scope is ever consulted: a request spec passes with the defect fully restored, which
# was watched happening. That shielding is a property of the callers, not of the scopes, and it
# disappears the moment a second caller arrives.
RSpec.describe MemberPolicy, type: :policy do
  # One example per marked cell of the members table in docs/AUTHORIZATION.md, named after the
  # capability rather than the controller action. The three columns the write rows mark are asserted
  # one by one rather than through `can_manage?`, so a change to what that predicate answers fails
  # here rather than passing quietly.
  describe_rule :show? do
    let(:member)  { create(:member) }
    let(:record)  { create(:member, group: member.group) }
    let(:context) { { user: member.user } }

    succeed "for a member holding no role, who may see the member list and each active or paused member's details"
  end

  describe_rule :create? do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { build(:member, group:) }
    let(:context) { { user: actor.user } }

    failed "for a member holding no role, who may not add a person to the group"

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
  end

  describe_rule :destroy? do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { create(:member, group:) }
    let(:context) { { user: actor.user } }

    failed "for a member holding no role, who may not remove a member from the group"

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
  end

  # A read the three columns that add a person keep while paused, which is the whole reason it is a rule of its own rather than `edit?`.
  describe_rule :oversee? do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { build(:member, group:) }
    let(:context) { { user: actor.user } }

    failed "for a member holding no role, who may not see who has left or not signed in yet"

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

    succeed "for a paused members administrator, because overseeing the list is a read" do
      let(:actor) { create(:member, :paused, :members_administrator, group:) }
    end
  end

  # Two rows of the table, one rule: granting or revoking a role, and making another member an
  # owner. The owner role is granted the way every other one is, so no mechanism could tell the two
  # decisions apart, and the table gives both to the owner alone.
  describe_rule :manage_roles? do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { create(:member, group:) }
    let(:context) { { user: actor.user } }

    failed "for a member holding no role"

    succeed "for an owner" do
      let(:actor) { create(:member, :owner, group:) }
    end

    failed "for an administrator, who may add a member but not grant one a role" do
      let(:actor) { create(:member, :administrator, group:) }
    end

    failed "for a members administrator" do
      let(:actor) { create(:member, :members_administrator, group:) }
    end

    failed "for an events administrator" do
      let(:actor) { create(:member, :events_administrator, group:) }
    end

    # It is in WRITE_RULES, so the status pre-check refuses it before the rule is reached. Without
    # that entry a paused owner would keep the one capability that hands out every other.
    failed "for a paused owner, because granting a role is a write" do
      let(:actor) { create(:member, :paused, :owner, group:) }
    end
  end

  # WHY: #505 AC5, an invitation builds its member invited, so adding a person is asked of an invited member that does not exist yet, and the row answers it as for any other.
  describe "an invited member being invited" do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { build(:member, :invited, group:) }
    let(:context) { { user: actor.user } }

    describe_rule :create? do
      failed "for a member holding no role, who may not add a person to the group"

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

      failed "for a paused owner, because adding a person is a write" do
        let(:actor) { create(:member, :paused, :owner, group:) }
      end
    end
  end

  # The row that gives an invited member's sight to the columns that add a person, and the paragraph that leaves them roles and withdrawing but no removal of one.
  describe "an invited member" do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { create(:member, :invited, group:) }
    let(:context) { { user: actor.user } }

    describe_rule :show? do
      failed "for a member holding no role"

      succeed "for an owner" do
        let(:actor) { create(:member, :owner, group:) }
      end

      succeed "for a paused owner, because seeing an invited member is a read" do
        let(:actor) { create(:member, :paused, :owner, group:) }
      end

      succeed "for an administrator" do
        let(:actor) { create(:member, :administrator, group:) }
      end

      succeed "for a members administrator" do
        let(:actor) { create(:member, :members_administrator, group:) }
      end

      succeed "for a paused members administrator, because seeing an invited member is a read" do
        let(:actor) { create(:member, :paused, :members_administrator, group:) }
      end

      failed "for an events administrator, whose column the row leaves blank" do
        let(:actor) { create(:member, :events_administrator, group:) }
      end
    end

    # WHY: #586 AC1 and AC5, the owner setting an invitee's roles before their Join, and nobody else.
    describe_rule :manage_roles? do
      succeed "for an owner" do
        let(:actor) { create(:member, :owner, group:) }
      end

      failed "for an administrator, who sees the invitee but may not grant a role" do
        let(:actor) { create(:member, :administrator, group:) }
      end

      failed "for a members administrator, who sees the invitee but may not grant a role" do
        let(:actor) { create(:member, :members_administrator, group:) }
      end

      failed "for an events administrator, to whom the invitee does not exist" do
        let(:actor) { create(:member, :events_administrator, group:) }
      end

      failed "for a paused owner, because granting a role is a write" do
        let(:actor) { create(:member, :paused, :owner, group:) }
      end
    end

    describe_rule :create? do
      failed "for an owner, who may not add somebody as invited through the member form" do
        let(:actor) { create(:member, :owner, group:) }
      end

      failed "for a members administrator" do
        let(:actor) { create(:member, :members_administrator, group:) }
      end

      failed "for an administrator" do
        let(:actor) { create(:member, :administrator, group:) }
      end
    end

    # WHY: #537 AC1 and AC4, the columns that add a person take back an invitation, and nobody else.
    describe_rule :withdraw? do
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

      failed "for a member holding no role, to whom the invitee does not exist"

      failed "for a paused owner, because withdrawing is a write" do
        let(:actor) { create(:member, :paused, :owner, group:) }
      end

      failed "for an owner, when the member has joined" do
        let(:actor)  { create(:member, :owner, group:) }
        let(:record) { create(:member, :active, group:) }
      end
    end

    describe_rule :destroy? do
      failed "for an owner, who may not remove an invited member" do
        let(:actor) { create(:member, :owner, group:) }
      end

      failed "for a members administrator" do
        let(:actor) { create(:member, :members_administrator, group:) }
      end

      failed "for an administrator" do
        let(:actor) { create(:member, :administrator, group:) }
      end
    end

    describe "the relation scope" do
      def scoped_for(actor) = described_class.new(nil, user: actor.user).apply_scope(Member.all, type: :active_record_relation)

      it "lists the invited member to an owner of their group" do
        owner = create(:member, :owner, group:)

        expect(scoped_for(owner)).to include record
      end

      it "lists the invited member to a paused owner, because the list is a read" do
        owner = create(:member, :paused, :owner, group:)

        expect(scoped_for(owner)).to include record
      end

      it "lists the invited member to an administrator of their group" do
        administrator = create(:member, :administrator, group:)

        expect(scoped_for(administrator)).to include record
      end

      it "lists the invited member to a members administrator of their group" do
        members_administrator = create(:member, :members_administrator, group:)

        expect(scoped_for(members_administrator)).to include record
      end

      it "hides the invited member from an events administrator, and keeps the rest of the group listed" do
        events_administrator = create(:member, :events_administrator, group:)
        listed = create(:member, group:)

        expect(scoped_for(events_administrator)).to include(listed)
        expect(scoped_for(events_administrator)).not_to include(record)
      end

      it "hides the invited member from a member holding no role, and keeps the rest of the group listed" do
        listed = create(:member, group:)

        expect(scoped_for(actor)).to include(listed)
        expect(scoped_for(actor)).not_to include(record)
      end

      it "hides the invited member from an owner of another group the same user is in" do
        owner = create(:member, :owner)
        create(:member, user: owner.user, group:)

        expect(scoped_for(owner)).not_to include record
      end
    end
  end

  # The row that gives an inactive member's details to the columns that add a person, who keep their writes on one, because a status change is how a member who left comes back.
  describe "an inactive member" do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { create(:member, :inactive, group:) }
    let(:context) { { user: actor.user } }

    describe_rule :show? do
      # WHY: GHI-568 AC1.
      failed "for a member holding no role"

      # WHY: GHI-568 AC1.
      failed "for an events administrator, whose column the row leaves blank" do
        let(:actor) { create(:member, :events_administrator, group:) }
      end

      # WHY: GHI-568 AC2.
      succeed "for an owner" do
        let(:actor) { create(:member, :owner, group:) }
      end

      # WHY: GHI-568 AC2.
      succeed "for an administrator" do
        let(:actor) { create(:member, :administrator, group:) }
      end

      # WHY: GHI-568 AC2.
      succeed "for a members administrator" do
        let(:actor) { create(:member, :members_administrator, group:) }
      end

      # WHY: GHI-568 AC2.
      succeed "for a paused members administrator, because seeing an inactive member is a read" do
        let(:actor) { create(:member, :paused, :members_administrator, group:) }
      end
    end

    describe "the relation scope" do
      def scoped_for(actor) = described_class.new(nil, user: actor.user).apply_scope(Member.all, type: :active_record_relation)

      # WHY: GHI-568 AC1.
      it "hides the inactive member from a member holding no role, and keeps the rest of the group listed" do
        listed = create(:member, group:)

        expect(scoped_for(actor)).to include(listed)
        expect(scoped_for(actor)).not_to include(record)
      end

      # WHY: GHI-568 AC1.
      it "hides the inactive member from an events administrator" do
        events_administrator = create(:member, :events_administrator, group:)

        expect(scoped_for(events_administrator)).not_to include record
      end

      # WHY: GHI-568 AC2.
      it "lists the inactive member to an owner of their group" do
        owner = create(:member, :owner, group:)

        expect(scoped_for(owner)).to include record
      end

      # WHY: GHI-568 AC2.
      it "lists the inactive member to an administrator of their group" do
        administrator = create(:member, :administrator, group:)

        expect(scoped_for(administrator)).to include record
      end

      # WHY: GHI-568 AC2.
      it "lists the inactive member to a members administrator of their group" do
        members_administrator = create(:member, :members_administrator, group:)

        expect(scoped_for(members_administrator)).to include record
      end
    end
  end

  # WHY: GHI-568 AC4. A paused member still belongs, so their page and their row stay open to every member.
  describe "a paused member" do
    let(:group)   { create(:group) }
    let(:actor)   { create(:member, group:) }
    let(:record)  { create(:member, :paused, group:) }
    let(:context) { { user: actor.user } }

    describe_rule :show? do
      succeed "for a member holding no role"
    end

    it "is listed to a member holding no role" do
      expect(described_class.new(nil, user: actor.user).apply_scope(Member.all, type: :active_record_relation)).to include record
    end
  end

  describe "the relation scope" do
    it "excludes members of a group the user has left" do
      user = create(:user)
      gone = create(:member, group: create(:member, :inactive, user:).group)
      kept = create(:member, group: create(:member, :active, user:).group)

      scoped = described_class.new(nil, user:).apply_scope(Member.all, type: :active_record_relation)

      expect(scoped).to include kept
      expect(scoped).not_to include gone
    end
  end
end
