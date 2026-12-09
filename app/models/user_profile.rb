# ## Schema Information
#
# Table name: `user_profiles`
#
# ### Columns
#
# Name                | Type               | Attributes
# ------------------- | ------------------ | ---------------------------
# **`id`**            | `integer`          | `not null, primary key`
# **`first_name`**    | `string(250)`      |
# **`last_name`**     | `string(250)`      |
# **`mobile_phone`**  | `string(50)`       |
# **`created_at`**    | `datetime`         | `not null`
# **`updated_at`**    | `datetime`         | `not null`
# **`user_id`**       | `integer`          | `not null`
#
# ### Indexes
#
# * `index_user_profiles_on_mobile_phone` (_unique_):
#     * **`mobile_phone`**
# * `index_user_profiles_on_user_id` (_unique_):
#     * **`user_id`**
#
# ### Foreign Keys
#
# * `user_id` (_ON DELETE => cascade ON UPDATE => cascade_):
#     * **`user_id => users.id`**
#
class UserProfile < ApplicationRecord
  belongs_to :user
  # One Save on Edit profile writes the name and the email together, in one transaction.
  # `update_only` is load-bearing: without it, attributes arriving with no `id` build a new user
  # rather than updating the one this profile belongs to, so it is also what keeps a request from
  # naming any account but the reader's own.
  accepts_nested_attributes_for :user, update_only: true

  validates :user_id, uniqueness: true

  validates :first_name, :last_name, length: { maximum: 250 }
  # TODO: Add as well a proper mobile phone format normalization/validation, mabye via special gem
  validates :mobile_phone, uniqueness: { case_sensitive: false }, length: { maximum: 50 }, allow_nil: true
  # nilify empty mobile phone because there is a unique index on the nullable `mobile_phone` database field
  normalizes :mobile_phone, with: ->(mobile_phone) { mobile_phone.strip.empty? ? nil : mobile_phone }
  # WHY: a context rather than a model-wide rule, because the empty profile `User` builds on create is what an email-only invitation, a sign-up and a join save; the profile form and the member import save in `:setup`.
  validates :first_name, :last_name, :mobile_phone, presence: true, on: :setup

  # WHY: every membership sorts by the name the list shows, which these two make.
  after_save -> { user.members.rekey(full_name) }, if: -> { saved_change_to_first_name? || saved_change_to_last_name? }

  # WHY: plain presence rather than `valid?(:setup)`, which would run the mobile's uniqueness query and fill `errors` on every request `ProfileSetup` asks it.
  def setup?
    first_name.present? && last_name.present? && mobile_phone.present?
  end

  # Fills the name and mobile an import brings, from anything read by attribute name such as a CSV row or a parsed member. An account that already exists keeps what its owner wrote, so only its blank fields are filled.
  def fill_blanks(source)
    %w[ first_name last_name mobile_phone ].each do |attribute|
      self[attribute] = source[attribute] if self[attribute].blank?
    end
  end


  # TODO: Maybe create a `full_name` field in the `members` table?
  #       And call `after_save` on `User[Profile]` to update it...
  def full_name
    if first_name.present? || last_name.present?
      "#{first_name} #{last_name}".strip
    else
      local_part = user.email.split("@").first.to_s
      # WHY: a `+` sub-address and digits name no one, and `compact_blank` because the email format admits a leading or doubled separator, which would otherwise draw an empty word.
      words = local_part.split("+").first.to_s.delete("0-9").split(/[._]/).compact_blank
      # WHY: the part as typed when it holds no word, so the avatar and the row's link never come out empty.
      words.map(&:capitalize).join(" ").presence || local_part
    end
  end

  # The outer two words rather than the first two: the columns are first and last, so a
  # `first_name` of "Anna Maria" is the only way a third word arrives and the surname is still the
  # last word.
  def initials
    words = full_name.split
    [ words.first, (words.last if words.many?) ].compact.map { it[0].upcase }.join
  end

  # "Ben C.", the form the event screen's manager and creator line draws. Both halves or neither:
  # a lone name has nothing to abbreviate, so it answers `full_name`, whose own fallback covers a
  # profile with no name at all.
  def short_name
    if first_name.present? && last_name.present?
      "#{first_name} #{last_name[0].upcase}."
    else
      full_name
    end
  end
end
