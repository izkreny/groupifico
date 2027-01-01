class RegistrationPolicy < ApplicationPolicy
  relation_scope { |relation| relation.joins(:event).merge(Event.where(group: user.current_groups)) }

  # The registration rows of the events table in docs/AUTHORIZATION.md. Every member sees who is
  # registered and what they answered.
  def show? = true

  # The registering row, and nobody else's: a registration is something somebody else puts you into, and what a member does with it afterwards is answer it. So `own?` is absent here and present on `update?`, which is the row that grants a member their own answer. Requesting a response is this row too, since it writes no answer.
  def create? = membership.can_manage?(:events) || manages_event?

  # Changing somebody else's answer is the three roles', and the manager's on their own event, so a
  # mistake made filling it is theirs to correct. `own?` is what grants everyone else their own answer.
  #
  # No `edit?` beside it: a registration has no form of its own, and the roster row that answers
  # one posts straight to `update`.
  def update? = own? || membership.can_manage?(:events) || manages_event?

  # Taking a registration away is the three roles', and the manager's on their own event, their own
  # registration included. A member holding none of them withdraws nothing: the answer to not
  # attending is `no`, which `update?` already covers.
  def destroy? = membership.can_manage?(:events) || manages_event?

  private
    def group_for(record) = record.event.group

    def own? = record.member_id == membership.id

    def manages_event? = record.event.manager_id == membership.id
end
