# Each member's place in the members list: an ICU sort key made from the name the list shows, so SQL orders by the Croatian alphabet with nothing registered on the connection, per ADR 0009.
module Member::Alphabetical
  extend ActiveSupport::Concern

  # WHY: on the member rather than the profile, because the order is the group's; a group in another language changes only this and re-keys.
  COLLATION_LOCALE = "hr"

  included do
    # WHY: `id` settles members who share a name, so a cursor on the pair never skips one.
    scope :alphabetically, -> { order(:sort_key, :id) }

    # WHY: on create alone, after `belongs_to :user` has saved a new user and its profile. A later name comes through `UserProfile` and `User`, since status and role saves reach a member through `group.members`, where a lazy profile read raises.
    before_create -> { assign_attributes Member.sort_key_attributes(user.profile.full_name) }
  end

  class_methods do
    # The key and the ICU version that made it, since a key made by another ICU version may sort differently.
    def sort_key_attributes(name)
      { sort_key: ICU::Collation::Collator.new(COLLATION_LOCALE).collation_key(name), sort_key_icu_version: ICU::Lib.version.to_s }
    end

    # WHY: `update_all`, one statement past validations and `updated_at`, because a new key is no change a reader of the member made.
    def rekey(name)
      update_all sort_key_attributes(name)
    end

    # Recomputes every key and writes only those whose key or ICU version differs, answering how many it wrote, so a second run writes nothing.
    def rekey_all
      includes(user: :profile).find_each.count do |member|
        member.assign_attributes sort_key_attributes(member.user.profile.full_name)
        member.changed? && member.update_columns(member.changes.transform_values(&:last))
      end
    end
  end
end
