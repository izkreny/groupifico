FactoryBot.define do
  factory :group do
    name { Faker::App.name }

    trait :with_all_attributes do
      description { Faker::Lorem.paragraph }
      address factory: %i[address with_all_attributes]
    end
  end
end
