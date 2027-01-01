# ## Schema Information
#
# Table name: `registrations`
#
# ### Columns
#
# Name                       | Type               | Attributes
# -------------------------- | ------------------ | ---------------------------
# **`id`**                   | `integer`          | `not null, primary key`
# **`answer`**               | `integer`          | `not null`
# **`answer_requested_at`**  | `datetime`         |
# **`created_at`**           | `datetime`         | `not null`
# **`updated_at`**           | `datetime`         | `not null`
# **`event_id`**             | `integer`          | `not null`
# **`member_id`**            | `integer`          | `not null`
#
# ### Indexes
#
# * `index_registrations_on_event_id`:
#     * **`event_id`**
# * `index_registrations_on_member_id`:
#     * **`member_id`**
# * `index_registrations_on_member_id_and_event_id` (_unique_):
#     * **`member_id`**
#     * **`event_id`**
#
# ### Foreign Keys
#
# * `event_id` (_ON DELETE => cascade ON UPDATE => cascade_):
#     * **`event_id => events.id`**
# * `member_id` (_ON DELETE => cascade ON UPDATE => cascade_):
#     * **`member_id => members.id`**
#
class Registration < ApplicationRecord
  belongs_to :member
  belongs_to :event

  # The answers somebody can give, in the order the answer buttons offer them. `unanswered` is not one of them: it is where every registration starts, and nobody sets it.
  ANSWERS = %w[ yes maybe no ].freeze

  # WHY: a yes or a no is the answer the group is after, so a `maybe` is still waiting on one as much as silence is. Both `response_due?` and `Event.awaiting_answer_from` read this list, so a row and a whole list cannot disagree about who is asked.
  UNSETTLED_ANSWERS = %w[ unanswered maybe ].freeze

  # WHY: the integers are written out because 1 is retired: it was a requested response, which `answer_requested_at` records now, and the answers people gave keep the values they are stored under.
  enum :answer, { unanswered: 0, yes: 2, maybe: 3, no: 4 }, default: :unanswered, validate: true

  scope :preloaded, -> { includes(member: :profile) }

  # An answer belongs to an event that can still take one, whoever is writing it. A domain
  # invariant rather than an authorization rule, and it lives here for the reason
  # `docs/AUTHORIZATION.md` gives for the last-active-owner guard: the tables decide who may act,
  # and "this event is over" is not a fact about the actor. Without it the screen's own guard was
  # the whole of the protection, and a posted answer to a concluded event still succeeded.
  #
  # Only an answer is checked, because being on the list of a closed event is no answer, and correcting a roster after the fact is the business of whoever fills it.
  validate :event_must_be_open_to_answers, if: -> { answered? && will_save_change_to_answer? }

  # WHY: the screens offer `Event#available_registration_answers` and this holds a stale form to the same list. It stays quiet where the rule above already refuses, so a concluded event gives one reason, not two.
  validate :answer_must_be_one_the_event_takes, if: -> { answered? && will_save_change_to_answer? && event&.open_to_answers? }

  # WHY: `answer_came_from_user?` is true for anything assigned since the row was loaded, a value it already held included, so a posted `unanswered` is refused on a row that is still unanswered too, where a check for a change would let it pass as saved.
  validate :answer_must_not_be_set_to_unanswered, on: :update, if: -> { unanswered? && answer_came_from_user? }

  # WHY: whether this member has said anything, which is a separate question from `response_due?`, because a `maybe` is both answered and due.
  def answered?
    ANSWERS.include?(answer)
  end

  # WHY: the one rule for who owes an answer, read by the events list row and mirrored by `Event.awaiting_answer_from` for To do. The hero card and the event screen do not read it, because they keep the question for every member who may answer. Being on the list is being asked, so no request has a part in it, and neither has the clock: an ended event asks the same members whether they went.
  def response_due?
    answer.in?(UNSETTLED_ANSWERS) && event.open_to_answers?
  end

  # WHY: the one rule for a first request, read by the roster row's plain paper plane and by `Event#request_all_responses` alike. Both are reachable by anyone the registering row admits, and requesting a response is not changing an answer, so only the request's time is written, and only for an active member, since a paused or inactive one never gets a request. Only on an event still open to answers, too, because a concluded or canceled one refuses the answer the request asks for. Whether a request went is the return value.
  #
  # WHY: the email waits for the outermost commit, because `deliver_later` enqueues at once into a queue database that a rollback here never reaches. `email: false` is a manager asking the group in its own chat instead, so the request is stamped exactly as it would be and only the email stays unsent.
  def request_response(by: nil, email: true)
    if unanswered? && !answer_requested_at? && member.active? && event.open_to_answers? && update!(answer_requested_at: Time.current)
      ActiveRecord.after_all_transactions_commit { RegistrationMailer.with(asker_name: by&.full_name).response_requested(self).deliver_later } if email
      true
    else
      false
    end
  end

  # WHY: the roster's Send again, kept apart from `request_response` so that a first request, the bulk one included, never mails somebody already asked. The `touch` records the new request's time, which the roster's dialog states; it skips validations, so the guards here are the only ones. The email waits for the outermost commit for the reason `request_response` gives.
  def request_response_again(by: nil)
    if unanswered? && answer_requested_at? && member.active? && event.open_to_answers? && touch(:answer_requested_at)
      ActiveRecord.after_all_transactions_commit { RegistrationMailer.with(asker_name: by&.full_name).response_requested(self).deliver_later }
      true
    else
      false
    end
  end

  private
    def answer_must_not_be_set_to_unanswered
      errors.add(:base, "An answer can't be set to unanswered.")
    end

    def event_must_be_open_to_answers
      errors.add(:base, "This event is concluded or canceled, so it no longer takes replies.") unless event&.open_to_answers?
    end

    def answer_must_be_one_the_event_takes
      errors.add(:base, "This event has ended, so it is a yes or a no.") unless event.available_registration_answers.include?(answer)
    end
end
