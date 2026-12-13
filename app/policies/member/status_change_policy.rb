class Member::StatusChangePolicy < ApplicationPolicy
  # The "See a member's status history and who made each change", "See their own status history and who made each change" and "Change a member's status" rows of docs/AUTHORIZATION.md: `own?` is every column's own history, and the rest is the same three columns `MemberPolicy` asks for each, through `can_manage?(:members)`. Seeing the history is a read, so a paused member keeps it; every other rule is a write.
  def index?   = own? || membership.can_manage?(:members)
  def create?  = membership.can_manage?(:members)
  def edit?    = membership.can_manage?(:members)
  def update?  = membership.can_manage?(:members)
  def destroy? = membership.can_manage?(:members)

  pre_check :conceal_invited_members!

  private
    def group_for(record) = record.member.group

    def own? = record.member_id == membership.id

    # WHY: the same answer `MemberPolicy` gives about an invited member, a `404` for whoever may not see one, because a refusal here would confirm the invitee exists; whoever may see one gets every rule, so the group can be set up before the invitee's Join, per docs/AUTHORIZATION.md.
    def conceal_invited_members!
      return unless record.member.invited?
      return if membership.can_manage?(:members)

      details[:not_found] = true
      deny!(:not_found)
    end
end
