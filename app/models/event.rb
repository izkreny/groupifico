# ## Schema Information
#
# Table name: `events`
#
# ### Columns
#
# Name               | Type               | Attributes
# ------------------ | ------------------ | ---------------------------
# **`id`**           | `integer`          | `not null, primary key`
# **`category`**     | `integer`          |
# **`description`**  | `text(100000)`     |
# **`ends_at`**      | `datetime`         | `not null`
# **`name`**         | `string(250)`      | `not null`
# **`starts_at`**    | `datetime`         | `not null`
# **`status`**       | `integer`          | `not null`
# **`created_at`**   | `datetime`         | `not null`
# **`updated_at`**   | `datetime`         | `not null`
# **`address_id`**   | `integer`          |
# **`creator_id`**   | `bigint`           | `not null`
# **`group_id`**     | `integer`          | `not null`
# **`manager_id`**   | `bigint`           |
#
# ### Indexes
#
# * `index_events_on_group_id`:
#     * **`group_id`**
#
# ### Foreign Keys
#
# * `address_id` (_ON DELETE => restrict ON UPDATE => cascade_):
#     * **`address_id => addresses.id`**
# * `group_id` (_ON DELETE => cascade ON UPDATE => cascade_):
#     * **`group_id => groups.id`**
#
class Event < ApplicationRecord
  belongs_to :group
  belongs_to :address, optional: true, touch: true
  accepts_nested_attributes_for :address, reject_if: -> { it.values.all?(&:empty?) }

  # The acting membership, read once. `Current.member` is the application's answer to "which
  # member is acting in this group", so this reads it rather than deriving a second answer from the
  # event's own group - a route change, not a result change: every controller that creates an event
  # is nested under the group it is created in, and `GroupScoped` sets `Current.group` from that
  # same segment of the URL.
  #
  # Outside a request there is no acting member and the lambda answers nil, which the required
  # association then refuses. That is the console, the job and `db/seeds.rb`, and each of them
  # already names its creator: an event nobody created is a record with no author, not a default
  # worth guessing.
  #
  # `new_record?` keeps it a create-time fill. The callback is unconditional and writes whatever
  # the lambda returns whenever the reader is nil, so without the guard a saved event whose creator
  # row had been destroyed would be handed to whoever validated it next. With it that write is a
  # harmless nil and the required association refuses the save, which is what such an event did
  # before this default existed.
  belongs_to :creator, class_name: "Member", foreign_key: "creator_id", inverse_of: :created_events,
    default: -> { Current.member if new_record? }
  belongs_to :manager, class_name: "Member", foreign_key: "manager_id", inverse_of: :managed_events, optional: true
  has_many :registrations, dependent: :destroy
  # WHY: `dependent: :destroy` loads this event's registrations and `touch: true` its address, which an event found through `group.events` may not do lazily. Preloaded here, so only a destroy pays for them rather than every action that finds the event; `prepend: true` because the association registered its own callback above, which would otherwise run first.
  before_destroy :preload_what_destroying_reads, prepend: true

  enum :status, %i[ unconfirmed confirmed concluded canceled ], default: :unconfirmed, validate: true
  enum :category, %i[ other rehearsal gig ], default: :other, validate: true

  validates_associated :address, :manager

  # The guarantee the `Current.member` default gave up. Deriving the creator from the event's own
  # group made a cross-group creator structurally impossible; reading it from `Current` moves that
  # to the caller's discipline, and the database says nothing at all - `events.creator_id` carries
  # no foreign key, only `address_id` and `group_id` do. So the model states the rule itself, the
  # way `EventsController#event_params` already states it for `manager_id` and `address_id`.
  #
  # `allow_nil` leaves the absent case to `belongs_to`, which already answers "must exist"; without
  # it an event created outside a request collects that error twice under two different wordings.
  # The lambda takes the record because Rails calls an `inclusion` delimiter with it - a zero-arity
  # one raises `ArgumentError` - and `group&.` because the callback runs ahead of the group
  # presence check. The fallback is what stops `group&.members` answering nil and the validator
  # sending `include?` to it; `Member.none` rather than `[]` only because it keeps the expression
  # one relation throughout, both being empty and neither raising.
  validates :creator, inclusion: { in: ->(event) { event.group&.members || Member.none } }, allow_nil: true

  validates :name, :starts_at, presence: true
  validates :name, length: { maximum: 250 }
  validates :description, length: { maximum: 25_000 }
  validates :ends_at, comparison: { greater_than: :starts_at }

  # WHY: with the enum's `canceled`, the three lists the events screen offers, and between them every event a group has: a canceled event is on that list whatever its dates, and any other is current or upcoming exactly when it is not past, so nothing falls through and nothing is on two. One predicate each, on `ends_at`, which is what makes that true rather than nearly true - a union of "has not started" and "has started but not ended" reads the clock three times and leaves a gap between the readings.
  #
  # `Time.current` rather than `Time.now`: both serialize to the same UTC instant, so the rows are
  # the same either way, but the system zone is not this application's and the first derivation
  # off a boundary - `.beginning_of_day`, `.to_date` - is where that stops being harmless.
  scope :current_and_upcoming, -> { not_canceled.where(ends_at: Time.current..) }
  scope :past,                 -> { not_canceled.where(ends_at: ...Time.current) }

  # WHY: a fourth list, outside that partition: the events waiting on whoever runs them, which today is every event still unconfirmed, whatever its dates, and every past one still confirmed, so neither slips by unnoticed. It overlaps the partition rather than joining it, so an event on it is always on Upcoming or Past as well.
  scope :to_do, -> { unconfirmed.or(past.confirmed) }

  # WHY: the events whose row puts a question to this member, `Registration#response_due?` on an event still `open_to_answers?` read across a list rather than a row: a question still waiting, and once the event has ended anyone whose attendance is still unknown, a `maybe` included. A subquery rather than a join, so an event stays one row and the list combines with `to_do` through `or`.
  scope :awaiting_answer_from, ->(member) do
    due = member.registrations.response_requested.or(member.registrations.where(answer: %i[ reserved maybe ], event: Event.past))
    where(status: OPEN_TO_ANSWERS, id: due.select(:event_id))
  end

  scope :preloaded, -> { includes(:address, :group, :registrations, creator: :profile, manager: :profile) }

  # The tallies the event card draws, with a zero for an answer nobody holds so the card draws the
  # same tags whatever the answers are.
  #
  # Ordered here rather than in the card, answers first, then the requested still unanswered, then the
  # places with no response requested, so the set of counted answers has one home: a view spelling
  # the same five out again would keep drawing five after a sixth value arrived.
  #
  # WHY: tallied from the `registrations` association rather than grouped in SQL, because every screen that draws the counts has already loaded it, so a list that preloads it draws every row's counts without a query per row.
  def answer_counts
    tallies = registrations.map(&:answer).tally
    counted = (Registration::ANSWERS | Registration.answers.keys).excluding("reserved") + [ "reserved" ]

    counted.index_with { tallies.fetch(it, 0) }
  end

  # Which registration belongs to the reader, read from the loaded association rather than queried,
  # so a list that preloads `registrations` answers it for every row without a query per row. A
  # caller with no acting member gets nil, because `registrations.member_id` is `NOT NULL` and so
  # matches nothing.
  def registration_for(member)
    registrations.find { it.member_id == member&.id }
  end

  def ongoing?
    starts_at.past? && ends_at.future?
  end

  # WHY: the one reading of "this event is over" by the clock, so the question's tense, the answers offered and whose response is due switch at the same moment.
  def ended? = ends_at.past?

  # Whether this event can still take an answer, which is a question about its status alone. An
  # event that has ended and that nobody has concluded is still worth answering - the roster is
  # what it is for - so the clock decides the tense of the question rather than whether it is
  # put at all; `EventsHelper#answer_prompt` is where that reading lives.
  #
  # The open statuses are named rather than the closed ones excluded, so a fifth status arrives
  # unable to take answers until somebody decides it should.
  OPEN_TO_ANSWERS = %w[ unconfirmed confirmed ].freeze

  def open_to_answers? = status.in?(OPEN_TO_ANSWERS)

  # WHY: the answers this event takes now, read by every answer row and by `Registration`'s own check, so the screens and the model offer the same list. Once the event has ended, whether somebody went is a yes or a no; a `maybe` given before it leaves that unknown, so it is not offered and its holder's response is due again.
  def available_registration_answers
    ended? ? Registration::ANSWERS.excluding("maybe") : Registration::ANSWERS
  end

  # The orders the event screen offers its list in, the first being the one it starts in.
  #
  # WHY: `status` sorts by the registration's `answer` and keeps its name, because it is the value browsers hold in the permanent `roster_order` cookie.
  ROSTER_ORDERS = %w[ name status ].freeze

  # Everyone on the list, by the name each row carries, whatever case it was typed in. By `status`, grouped by where each stands first: the answers in the order the answer row offers them, then the two unanswered values from the one nearest an answer - the enum declares them in the order a registration moves through, so that is their declaration reversed. `descending` turns either order round whole.
  #
  # WHY: the name order is the member's stored sort key, the members list's own order, so the two lists agree. An Array, so a caller asking `any?` before drawing the rows costs no second query.
  def roster(order: ROSTER_ORDERS.first, descending: false)
    answers = Registration::ANSWERS + (Registration.answers.keys - Registration::ANSWERS).reverse

    # WHY: each member's group too, which the roster's per-row `allowed_to?(:show?, member)` reads, so the list loads the group once rather than once a row.
    sorted = registrations.preloaded.includes(member: :group).joins(:member)
    sorted = sorted.in_order_of(:answer, answers) if order == "status"
    sorted = sorted.merge(Member.alphabetically)
    (descending ? sorted.reverse_order : sorted).to_a
  end

  # Filling the event, all or nothing: a set refused part way through leaves nobody half-listed.
  # `reserved` rather than a posted answer, because being put on the list holds a place and requests
  # nothing; requesting a response is a separate act, and answering is the member's own move after that.
  #
  # Here rather than in the controller because creating several registrations at once is what the
  # event does, not what a request does; the controller decides who is in the set and this decides
  # what happens to them.
  def reserve(members)
    transaction do
      members.map { registrations.create!(member: it, answer: :reserved) }
    end
  end

  # WHY: the event form's list, saved with the event, all or nothing: a member added holds a place and a member taken off loses theirs in the same transaction, so a refused reservation removes nobody either.
  def update_roster(arriving:, leaving:)
    transaction do
      reserve(arriving)
      leaving.destroy_all
    end
  end

  # WHY: every active member off the list gets a held place, and nothing else moves. Record by record through `reserve` rather than `insert_all`, so every registration runs its callbacks. The read happens inside the transaction, which SQLite opens immediate, so no registration can land between it and the writes. Returns how many places were reserved.
  def reserve_all_active_members
    reserve(unregistered_active_members).size
  end

  # Whether `reserve_all_active_members` would add anybody, read by the roster before it offers the button.
  def anyone_left_to_reserve? = unregistered_active_members.exists?

  # WHY: the new event form's confirm sheet names this number before the request option asks anybody, as the empty roster's sheet does before "Request response from all active members": on an unsaved event or an empty list `fill_list` reserves exactly these members and asks them all while the event is open to answers. It is read when the form is drawn, so it cannot follow a closed status picked on the same form, the gap #101 records.
  def left_to_reserve_count = unregistered_active_members.count

  # WHY: the form's choice of how to fill the list is a request to act after the save, not a fact about the event, so it is a virtual attribute `EventsController` passes on rather than a column.
  attribute :list_filling, :string

  # WHY: requesting a response moves held places only, so requesting from everyone holds their places first, and both land or neither does. Anything else fills nothing, which is what the form's Not now posts.
  def fill_list(by: nil, email: true)
    case list_filling
    when "reserve" then reserve_all_active_members
    when "request"
      transaction do
        reserve_all_active_members
        request_all_responses(by:, email:)
      end
    end
  end

  # WHY: requests a response from every active member holding a place, in one transaction. Being off the list is a choice, so nobody joins it through a request. An answer is the member's own and is never overruled, and a paused or inactive member never gets a request. Record by record rather than `update_all`, so every place moves through `Registration#request_response`, which emails the member it asked unless `email` is false. The read and the writes share one transaction, which SQLite opens immediate, so no registration can land between them. Returns how many moved.
  def request_all_responses(by: nil, email: true)
    transaction do
      active_members_reserved_registrations.count { it.request_response(by:, email:) }
    end
  end

  # Whether `request_all_responses` would move anybody, read by the roster before it offers
  # "Request response for every reserved spot". Reads the same set and the same `open_to_answers?` rule `Registration#request_response` applies, so the offer and the action cannot disagree.
  def anyone_left_to_request?
    open_to_answers? && active_members_reserved_registrations.exists?
  end

  # WHY: the roster's confirm sheet names this number before "Request response for every reserved spot" sends anything, so it counts the very set `request_all_responses` moves and the sheet cannot promise a different number than the confirm sends. Read only where `anyone_left_to_request?` already holds, which is what applies `open_to_answers?`.
  def left_to_request_count = active_members_reserved_registrations.count

  # WHY: the roster's "Request response from all active members" does what the form's request option does to a new event, so it is offered only on a list as empty as a new event's: no registration at all, a paused member's spot included, on an event still open to answers, with an active member to ask.
  def empty_list_to_request? = open_to_answers? && registrations.empty? && anyone_left_to_reserve?

  # TODO: add event's time_zone context
  def same_day?
    starts_at.to_date == ends_at.to_date
  end

  def shift_by(duration)
    self.tap do |event|
      event.starts_at += duration
      event.ends_at   += duration
    end
  end

  # A copy is a new event, so it has no assignment to keep: a manager whose membership is no longer
  # active is not handed the copy, which starts with nobody in charge instead. Settled on #312.
  def duplicate
    self.dup.tap do |event|
      # WHY: `dup` copies `group_id` and `address_id` but not the loaded group and address, which the form reads.
      event.group = group
      event.address = address
      event.status = Event.new.status
      event.manager = nil unless manager&.active?
    end
  end

  private
    def active_members_reserved_registrations = registrations.reserved.where(member: group.members.active).preloaded
    def unregistered_active_members = group.members.active.without_registration_for(self)

    def preload_what_destroying_reads
      ActiveRecord::Associations::Preloader.new(records: [ self ], associations: %i[ address registrations ]).call
    end
end
