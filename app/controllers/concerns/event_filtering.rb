# The events list's filter, built in one place for every screen that asks what it holds.
module EventFiltering
  extend ActiveSupport::Concern

  private
    # WHY: `Event::Filter` picks the list and every filter from its own literals, because the parameters are a member's input, and anything built out of them and sent to the relation is a door onto every scope the model has. Anything it does not offer is dropped, so a mistyped URL degrades to the upcoming list. What To do holds is three policy answers, each asked of a record with nothing on it but the group and the member: whether they may answer their own registration, whether they may edit the group's events, which is what confirming or concluding the events waiting on whoever runs them takes, and whether they may edit an event they manage, which is what confirming or concluding their own takes. All three are writes, so a paused member's To do is empty.
    def event_filter(group, member, params)
      Event::Filter.from(member, params,
        may_edit: allowed_to?(:update?, Event.new(group:)),
        may_edit_managed: allowed_to?(:update?, Event.new(group:, manager: member)),
        may_answer: allowed_to?(:update?, Registration.new(member:, event: Event.new(group:))))
    end
end
