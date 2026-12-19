module Member::Statuses
  extend ActiveSupport::Concern

  # WHY: a lambda rather than the attribute's current value, which a second change on the same record would inherit from the first; the first change and any later one given no date both start today, spelled once.
  STARTS_TODAY = -> { Date.current }

  included do
    # WHY: each value names its stored integer, so the declaration can read in lifecycle order while the integers already in the column keep their meaning. `order(:status)` still sorts by those integers, `active` before `paused`.
    enum :status, { invited: 3, active: 0, paused: 1, inactive: 2 }, default: :active, validate: true

    # The members who belong to their group: `inactive` has left and `invited` has not been let in yet, so neither is one of the group's people nor reaches anything of it. One spelling, because the user's groups, the group's member count and the event list form all ask it, and a status added later has one place to be counted in or out.
    scope :current, -> { where(status: %i[ active paused ]) }

    # WHY: from the start of the first active period rather than the row's `created_at`, so a member who came back after a pause keeps their first start and the days an invitation waited count for nothing; the id settles members who started on the same day.
    scope :longest_first, -> {
      first_active = Member::StatusChange.active.where(Member::StatusChange.arel_table[:member_id].eq(arel_table[:id])).select(Member::StatusChange.arel_table[:starts_on].minimum)
      order(Arel::Nodes::Grouping.new(first_active.arel).asc, :id)
    }

    # WHY: `autosave: false`, because a change a manager is adding sits in this association's target while the member's own save runs its transition, and autosaving it there would insert it beside the audit trail's row for the same day.
    has_many :status_changes, autosave: false

    # The day the next change starts on and who makes it, read by the audit trail for the first change and every later one alike, so the start date's refusals land on the form's own field.
    attribute :status_starts_on, :date, default: STARTS_TODAY
    attr_writer :status_updater

    # WHY: states by name beside the enum and never with `value:`, which breaks creation, per ADR 0008; the enum keeps the integers. `prefix: false` stops the integration generating `status_*` duplicates of the enum's own methods, which nothing calls.
    state_machine :status, enum: { prefix: false } do
      state :invited, :active, :paused, :inactive

      event :join do
        transition invited: :active
      end

      # WHY: from `invited` too, so a manager can set the group up for an invitee before their Join, per docs/AUTHORIZATION.md; to `active` that is `join` itself.
      event :pause do
        transition %i[ invited active inactive ] => :paused
      end

      # WHY: never from `invited`, because an invitee who never joined has nothing to leave; the three columns remove them instead.
      event :deactivate do
        transition %i[ active paused ] => :inactive
      end

      event :activate do
        transition %i[ paused inactive ] => :active
      end

      audit_trail class: Member::StatusChange, context: %i[ status_starts_on status_updater ], if: :starts_a_new_day?

      before_transition do: :find_the_days_change
      before_transition on: :join, do: :take_over_the_invitation
      after_transition  do: :fold_into_the_days_change

      # WHY: before the save rather than after it, inside the transition's transaction, per ADR 0008, so a change a validation refuses rolls the removal back with it.
      before_transition from: :active, to: %i[ paused inactive ], do: :remove_registrations_from_the_start_date
    end

    # WHY: `invited` is where an invitation starts and nothing else, so no update moves a member into it. A member with registrations set back to invited would keep their places on rosters every member reads, which is the one thing an invited member must never be seen on.
    validate :not_moved_into_invited, on: :update
    validate :status_starts_on_in_order, on: :update, if: :status_changed?
  end

  # The one way a status moves: the event that reaches `to` from the current status, fired with the day it starts on and who made it. The same status fires nothing and records nothing.
  def change_status(to, starts_on: STARTS_TODAY.call, updater: Current.member)
    return true if to.to_s == status

    self.status_starts_on = starts_on
    self.status_updater   = updater

    if (event = status_transitions(to: to.to_s.to_sym).first&.event)
      fire_status_event(event)
    else
      errors.add(:status, :inclusion)
      false
    end
  end

  def status_updater
    @status_updater || Current.member
  end

  # WHY: the earliest change rather than `created_at`, because a manager can move the first change's day on the status history, and a member is dated from where that history starts.
  def started_on
    status_changes.minimum(:starts_on)
  end

  private
    def not_moved_into_invited
      errors.add(:status, "cannot be changed to invited") if status_changed? && invited?
    end

    def status_starts_on_in_order
      latest = latest_status_change

      if status_starts_on.blank?
        errors.add(:status_starts_on, :blank)
      elsif status_starts_on.future?
        errors.add(:status_starts_on, "cannot be after today")
      elsif latest && status_starts_on < latest.starts_on
        errors.add(:status_starts_on, "cannot be before #{latest.starts_on.strftime(Member::StatusChange::DATE_FORMAT)}, when the current status started")
      end
    end

    # A change on a day that already has one takes that row over rather than adding a second, so the audit trail writes a row only for a day that has none. Read before the transition, since the audit trail's own row is on the day by the time it runs.
    def find_the_days_change
      @days_change = status_changes.find_by(starts_on: status_starts_on)
    end

    # WHY: joining turns the invitation's own change active and keeps its day, rather than writing a change of its own, because how long an invitation waited is not worth a row in the history.
    def take_over_the_invitation
      @days_change = latest_status_change
    end

    def starts_a_new_day?
      @days_change.nil?
    end

    # The day's change takes the new status and updater, unless that repeats the change before it, which then stands alone, so two neighbours never share a status.
    def fold_into_the_days_change
      return unless @days_change

      previous = status_changes.where(starts_on: ...status_starts_on).order(:starts_on).last

      if previous&.status == status
        @days_change.destroy!
      # WHY: a day's change that already holds the new status is the one a removed latest change hands the member back to, which keeps whoever wrote it.
      elsif @days_change.status != status
        @days_change.update!(status:, updater: status_updater)
      end
    end

    def latest_status_change
      status_changes.order(:starts_on).last
    end

    # WHY: an answer on an event that has ended stays, since it may be the record that the member was there, and a concluded or canceled event is never touched, per ADR 0008.
    #
    # WHY: a blank start date removes nothing and leaves the refusal to `status_starts_on_in_order`, which runs after this callback and puts it on the form's field.
    def remove_registrations_from_the_start_date
      return if status_starts_on.blank?

      from_the_start = registrations.joins(:event).where(events: { status: Event::OPEN_TO_ANSWERS, ends_at: status_starts_on.beginning_of_day.. })
      from_the_start.where(events: { ends_at: Time.current.. }).or(from_the_start.where.not(status: Registration::ANSWERS)).destroy_all
    end
end
