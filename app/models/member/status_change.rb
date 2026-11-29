# ## Schema Information
#
# Table name: `member_status_changes`
#
# ### Columns
#
# Name              | Type               | Attributes
# ----------------- | ------------------ | ---------------------------
# **`id`**          | `integer`          | `not null, primary key`
# **`starts_on`**   | `date`             | `not null`
# **`status`**      | `integer`          | `not null`
# **`created_at`**  | `datetime`         | `not null`
# **`updated_at`**  | `datetime`         | `not null`
# **`member_id`**   | `integer`          | `not null`
# **`updater_id`**  | `integer`          |
#
# ### Indexes
#
# * `index_member_status_changes_on_member_id_and_starts_on` (_unique_):
#     * **`member_id`**
#     * **`starts_on`**
# * `index_member_status_changes_on_updater_id`:
#     * **`updater_id`**
#
# ### Foreign Keys
#
# * `member_id` (_ON DELETE => cascade ON UPDATE => cascade_):
#     * **`member_id => members.id`**
# * `updater_id` (_ON DELETE => nullify ON UPDATE => cascade_):
#     * **`updater_id => members.id`**
#

# One change of a member's status: from `starts_on` on, the member's status is `status`. A period is never stored; it runs from one change to the day before the next, per ADR 0008.
#
# `add`, `revise` and `remove` are the history's own writes, the member page's add, edit and remove. A write that moves the member's current status goes through `Member#change_status`, so its transition runs; every other write touches the rows alone, so nothing is sent and no registration moves.
class Member::StatusChange < ApplicationRecord
  DATE_FORMAT = "%-d %b %Y"

  belongs_to :member
  # WHY: required on every write, because every write sets it, while the column stays nullable so the foreign key can clear it when its member is deleted and the change survives with no author.
  belongs_to :updater, class_name: "Member"

  enum :status, Member.statuses, validate: true

  # WHY: `state_machines-audit_trail` writes the new state through `to=` and each context value through a writer named after the `Member` attribute it reads, while the columns are named for what they hold.
  alias_attribute :to, :status
  alias_attribute :status_starts_on, :starts_on
  alias_method :status_updater=, :updater=

  # WHY: `:history`, so the audit trail's own inserts, which every transition makes, are never held to rules written for a manager's form.
  validates :starts_on, presence: true, on: :history
  validate :starts_on_not_after_today, :starts_on_between_its_neighbours, :starts_on_from_the_first_change, :not_made_invited, on: :history

  # Adds this new change to its member's history. On or after the latest change's day it is a change of the current status; further back it takes its place between its neighbours, or takes over the change already on its day.
  def add(updater: Current.member)
    self.updater = updater
    return false unless valid?(:history)

    if starts_on >= member.status_changes.maximum(:starts_on)
      move_the_current_status(status, starts_on:, updater:)
    else
      transaction do
        (member.status_changes.find_by(starts_on:) || self).update!(status:, updater:)
        merge_neighbours_sharing_a_status
      end
      true
    end
  end

  def revise(status: self.status, starts_on: self.starts_on, updater: Current.member)
    assign_attributes(status:, starts_on:, updater:)
    return false unless valid?(:history)

    if latest? && status_changed?
      revise_the_current_status(updater:)
    else
      transaction do
        save!
        merge_neighbours_sharing_a_status
      end
      true
    end
  end

  def remove(updater: Current.member)
    if !removable?
      errors.add(:base, only? ? "This is the member's only change, so it cannot be removed." : "This change cannot be removed, since the member would be invited again.")
      false
    elsif latest?
      remove_the_current_status(updater:)
    else
      transaction do
        destroy!
        merge_neighbours_sharing_a_status
      end
      true
    end
  end

  # WHY: the latest change before an invitation would put the member back into invited, which no transition reaches, so it is refused as the only change is.
  def removable?
    !only? && !(latest? && predecessor.invited?)
  end

  def latest?
    successor.nil?
  end

  # The days this change may start on: an added one from the member's first change on, an edited one after the change before it and before the change after it, and never after today.
  def starts_on_range
    if new_record?
      member.status_changes.minimum(:starts_on)..Date.current
    else
      (predecessor&.starts_on&.next_day)..[ successor&.starts_on&.prev_day, Date.current ].compact.min
    end
  end

  def predecessor
    siblings.where(starts_on: ...starts_on_in_database).order(:starts_on).last
  end

  def successor
    siblings.where(starts_on: starts_on_in_database.next_day..).order(:starts_on).first
  end

  private
    def siblings
      member.status_changes.where.not(id:)
    end

    def only?
      siblings.none?
    end

    # WHY: the row keeps its old status while its new day is saved, so `change_status` finds it on that day and turns it to the new status itself, which is the path that runs the transition and records nothing twice.
    def revise_the_current_status(updater:)
      revised = status
      self.status = status_in_database

      moved = transaction do
        save!
        move_the_current_status(revised, starts_on:, updater:) or raise ActiveRecord::Rollback
      end

      self.status = revised unless moved
      moved.present?
    end

    def remove_the_current_status(updater:)
      previous = predecessor

      moved = transaction do
        destroy!
        move_the_current_status(previous.status, starts_on: previous.starts_on, updater:) or raise ActiveRecord::Rollback
      end

      moved.present?
    end

    def move_the_current_status(to, starts_on:, updater:)
      moved = member.change_status(to, starts_on:, updater:)
      member.errors.each { errors.add(it.attribute == :status_starts_on ? :starts_on : it.attribute, it.message) } unless moved
      moved
    end

    def merge_neighbours_sharing_a_status
      member.status_changes.order(:starts_on).each_cons(2) { |earlier, later| later.destroy! if later.status == earlier.status }
    end

    def starts_on_not_after_today
      errors.add(:starts_on, "cannot be after today") if starts_on&.future?
    end

    def starts_on_between_its_neighbours
      return unless persisted? && starts_on && !starts_on.future?

      after  = predecessor&.starts_on
      before = successor&.starts_on
      return if (after.nil? || starts_on > after) && (before.nil? || starts_on < before)

      errors.add :starts_on, if after && before
        "must be between #{after.next_day.strftime(DATE_FORMAT)} and #{before.prev_day.strftime(DATE_FORMAT)}"
      elsif after
        "must be after #{after.strftime(DATE_FORMAT)}"
      else
        "must be before #{before.strftime(DATE_FORMAT)}"
      end
    end

    # WHY: a change added before the first one would open the history on a period before the member was ever invited or joined; the first change's own date is moved by editing it, which merges what follows.
    def starts_on_from_the_first_change
      first = member.status_changes.minimum(:starts_on)
      errors.add(:starts_on, "cannot be before #{first.strftime(DATE_FORMAT)}, when the history starts") if new_record? && starts_on && first && starts_on < first
    end

    def not_made_invited
      errors.add(:status, "cannot be changed to invited") if invited? && (new_record? || status_changed?)
    end
end
