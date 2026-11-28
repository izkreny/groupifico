class Member::StatusChangePolicy < ApplicationPolicy
  # The "See a member's status history and who made each change" and "Change a member's status" rows of docs/AUTHORIZATION.md, the same three columns `MemberPolicy` asks for each, through `can_manage?(:members)`. Seeing the history is a read, so a paused members administrator keeps it; every other rule is a write.
  def index?   = membership.can_manage?(:members)
  def create?  = membership.can_manage?(:members)
  def edit?    = membership.can_manage?(:members)
  def update?  = membership.can_manage?(:members)
  def destroy? = membership.can_manage?(:members)

  pre_check :conceal_invited_members!

  private
    def group_for(record) = record.member.group

    # WHY: the same answer `MemberPolicy` gives about an invited member, a `404` for whoever may not see one, because a refusal here would confirm the invitee exists; and no write for anyone, because leaving `invited` is the invitee's own Join, per docs/AUTHORIZATION.md.
    def conceal_invited_members!
      return unless record.member.invited?
      return deny! if membership.can_manage?(:members) && write_rule?
      return if membership.can_manage?(:members)

      details[:not_found] = true
      deny!(:not_found)
    end
end
