FactoryBot.define do
  factory :feedback do
    user
    description { "The event list does not scroll on my phone." }
  end
end
