class MemberPolicy < ApplicationPolicy
  # An invited member, one not joined yet, and an inactive one, who has left, are listed only to the members who may add a person to their group, per docs/AUTHORIZATION.md. Paused ones included, because seeing one is a read.
  relation_scope do |relation|
    relation.where(group: user.current_groups).where.not(status: %i[ invited inactive ])
      .or(relation.where(group: user.current_memberships.managing(:members).select(:group_id)))
  end

  pre_check :conceal_invited_members!
  pre_check :conceal_inactive_members!

  # The members table in docs/AUTHORIZATION.md, one rule per row. `can_manage?(:members)` matches
  # exactly the three columns those rows mark - `owner`, `administrator` and `members_administrator`
  # - because `Role#grants?` answers true for the first two on every module and for the third on
  # this one. Nothing here names a role.
  def show? = true

  def create?  = membership.can_manage?(:members)
  def destroy? = membership.can_manage?(:members)

  # Seeing who has left the group and who has not signed in yet, for the three columns that add a person. A read, so it stays out of `WRITE_RULES` and a paused members administrator keeps it while losing every write.
  def oversee? = membership.can_manage?(:members)

  # Withdrawing an invitation, for the columns that add a person, because they are the ones who invited. Invited members only, so the member page's control and the action read one answer.
  def withdraw? = record.invited? && membership.can_manage?(:members)

  # Granting or revoking a role, and making another member an owner, are the owner's alone: two
  # rows of the table, one rule, because no mechanism could tell the two apart - the owner role is
  # granted the same way every other one is. The member page's Roles tab asks it before drawing Edit
  # roles, and `Members::RolesController` asks it of the form and of the save; an invitation takes no roles at all, so an invitee's come from here.
  def manage_roles? = membership.owner?

  private
    def group_for(record) = record.group

    # An invited member does not exist for anybody who may not add a person, the `oversee?` columns; those get every read, the owner's `manage_roles?`, so the group can be set up before the invitee's Join, and `withdraw?`, which takes the invitation back, and no other write, per docs/AUTHORIZATION.md. Runs after the inherited pre-checks, so `membership` is already known to be current.
    #
    # WHY: a persisted one only, because the member an invitation is building is invited from the start and hides from nobody until it is saved; `create?` on it is the *Add a person* row like any other.
    def conceal_invited_members!
      return unless record.invited? && record.persisted?
      return deny! if membership.can_manage?(:members) && write_rule? && %i[ manage_roles? withdraw? ].exclude?(result.rule)
      return if membership.can_manage?(:members)

      details[:not_found] = true
      deny!(:not_found)
    end

    # WHY: unlike an invited member, who is withdrawn rather than removed, an inactive one stays open to every write of the `oversee?` columns, per docs/AUTHORIZATION.md.
    def conceal_inactive_members!
      return unless record.inactive?
      return if membership.can_manage?(:members)

      details[:not_found] = true
      deny!(:not_found)
    end
end
