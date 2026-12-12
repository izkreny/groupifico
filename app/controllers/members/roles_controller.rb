class Members::RolesController < ApplicationController
  # A posted role name outside `Role::NAMES` is refused rather than dropped: an all-unknown list
  # would filter to nothing, and `roles=` reads nothing as "hold no roles", which would revoke
  # every role the member has and answer with a success.
  rescue_from Role::UnknownName, with: :refuse_unknown_role

  include MemberScoped
  include OwnerlessGroupRefusal

  # WHY: both actions ask `manage_roles?` directly, the owner's two rows of docs/AUTHORIZATION.md, so a member it refuses gets no form to fill, and a save from anyone it refuses is refused whatever it carries, unchanged roles included.
  def edit
    authorize! @member, to: :manage_roles?
  end

  # WHY: `update!`, because the save is the roles alone and both refusals it can meet raise. The last owner's raises `RecordNotDestroyed`, which `OwnerlessGroupRefusal` answers on the member page with its alert. A role another posted role implies raises `RecordInvalid` from `Member`, which rolls the replaced rows back and which Rails' default `rescue_responses` answers `422`, since only a crafted request posts one.
  def update
    authorize! @member, to: :manage_roles?

    @member.update!(roles: role_records)
    redirect_to group_member_path(@group, @member), notice: "Roles were successfully updated.", status: :see_other
  end

  private
    # Roles arrive as names and the association writer wants records, so the swap happens here
    # rather than as a second writer on the model that accepts both. Repeats collapse, and an empty
    # list stays an instruction rather than an omission, and it means "hold no roles".
    #
    # WHY: a name the member already holds keeps its row. Swapping it for a fresh record destroys
    # the old row first, and `Role`'s owner guard refuses that for the group's last owner even
    # though the role stays, so the only owner could not save their own roles at all.
    def role_records
      role_names = params.expect(member: [ roles: [] ])[:roles].compact_blank.uniq
      raise Role::UnknownName if role_names.difference(Role::NAMES).any?

      held_by_name = @member.roles.index_by(&:name)
      role_names.map { held_by_name[it] || Role.new(name: it) }
    end

    def refuse_unknown_role
      head :unprocessable_content
    end
end
