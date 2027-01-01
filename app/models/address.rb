# ## Schema Information
#
# Table name: `addresses`
#
# ### Columns
#
# Name                   | Type               | Attributes
# ---------------------- | ------------------ | ---------------------------
# **`id`**               | `integer`          | `not null, primary key`
# **`building_number`**  | `string(250)`      |
# **`city`**             | `string(250)`      |
# **`country_code`**     | `string(5)`        |
# **`latitude`**         | `float`            |
# **`longitude`**        | `float`            |
# **`name`**             | `string(250)`      | `not null`
# **`postal_code`**      | `string(100)`      |
# **`state_code`**       | `string(50)`       |
# **`street_name`**      | `string(250)`      |
# **`created_at`**       | `datetime`         | `not null`
# **`updated_at`**       | `datetime`         | `not null`
#
class Address < ApplicationRecord
  has_one :group
  has_many :events

  normalizes :country_code, with: ->(country_code) { country_code.strip.upcase }

  validates :name, presence: true
  validates :building_number, :city, :name, :street_name, length: { maximum: 250 }
  validates :postal_code, length: { maximum: 100 }
  validates :state_code, length: { maximum: 50 }
  validates :country_code, length: { maximum: 5 }
  validates :latitude, :longitude, numericality: true, allow_nil: true

  # The group this place belongs to: the one that calls it home, or else the one whose events use it.
  # One group either way, because nothing can point two groups at one address - `AddressPolicy#owners`
  # carries that evidence.
  def owning_group
    group || Group.find_by(id: events.select(:group_id))
  end

  def name_only?
    [ street_name, building_number, city, postal_code, state_code, country_code, latitude, longitude ].none?(&:present?)
  end
end
