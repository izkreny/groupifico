# ## Schema Information
#
# Table name: `roles`
#
# ### Columns
#
# Name              | Type               | Attributes
# ----------------- | ------------------ | ---------------------------
# **`id`**          | `integer`          | `not null, primary key`
# **`name`**        | `string`           | `not null`
# **`created_at`**  | `datetime`         | `not null`
# **`updated_at`**  | `datetime`         | `not null`
# **`member_id`**   | `integer`          | `not null`
#
# ### Indexes
#
# * `index_roles_on_member_id`:
#     * **`member_id`**
# * `index_roles_on_member_id_and_name` (_unique_):
#     * **`member_id`**
#     * **`name`**
#
# ### Foreign Keys
#
# * `member_id` (_ON DELETE => cascade ON UPDATE => cascade_):
#     * **`member_id => members.id`**
#
class Role < ApplicationRecord
  # The one role name the code says out loud. Every other name is derived - `Member#can_manage?`
  # builds `"#{module_name}_administrator"` from the module it is asked about - but the group's own
  # rows belong to this one alone, so `#owner?` below and `Group#owned_by_anyone_but?` both need it
  # spelled out, and it belongs in one place.
  OWNER = "owner".freeze

  # The vocabulary. A further module role is an entry here and nothing else: no migration, and no
  # policy change, because `Member#can_manage?` derives the name it looks for from the module. A
  # module gets its role when its model does, which is what admitted `members_administrator` and
  # what keeps a module whose model is still unwritten out of the list.
  NAMES = [ OWNER, "administrator", "events_administrator", "members_administrator" ].freeze

  # Raised where a name outside the vocabulary has to stop the work rather than fail a validation:
  # `Members::RolesController` refuses the request with it, because dropping the name instead would read
  # as "hold no roles" and revoke the ones the member has.
  UnknownName = Class.new(StandardError)

  belongs_to :member

  validates :name, inclusion: { in: NAMES }, uniqueness: { scope: :member_id }

  # The other half of the invariant `Member` states: revoking the last owner's role would leave the
  # group ownerless just as surely as removing them would. Both ends have to guard it, because
  # `roles = [...]` destroys the rows it drops without the member ever being touched.
  before_destroy :ensure_the_group_keeps_an_owner

  # Where `owner` implies `administrator`, and both imply every module role. One row per role a
  # member actually holds, and the implication lives here instead.
  def grants?(module_name)
    name.in?(self.class.granting(module_name))
  end

  # The role names that grant a module, for a query that has to ask in SQL what `#grants?` asks of a loaded row.
  def self.granting(module_name) = [ OWNER, "administrator", "#{module_name}_administrator" ]

  # The question above cannot ask this one. It admits `administrator` for every module, so no
  # module name distinguishes the two, and several rows of the capability table are the owner's
  # alone - editing the group, deleting it, and granting a role.
  def owner? = name == OWNER

  # Whether holding this role already grants the named one, which is what the roles form's switches lock.
  # The owner implies every other name, and only `#owner?` can say so, because `#grants?` admits
  # `administrator` for every module. A module role is implied wherever `#grants?` answers its
  # module, and `administrator` carries no module suffix, so nothing but the owner implies it.
  def implies?(other_name)
    return false if other_name == name
    return true if owner?

    module_name = other_name.delete_suffix("_administrator")
    module_name != other_name && grants?(module_name)
  end

  private
    # A member on their way out takes their roles with them, and `Member`'s own guard has already
    # decided whether that removal is allowed; asking again here would refuse the group's last
    # owner being removed alongside the group itself.
    def ensure_the_group_keeps_an_owner
      return unless owner?
      return if destroyed_by_association
      return if member.group.owned_by_anyone_but?(member)

      throw :abort
    end
end
