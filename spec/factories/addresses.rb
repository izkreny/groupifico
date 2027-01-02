FactoryBot.define do
  factory :address do
    name { Faker::TvShows::Simpsons.location }

    trait :with_all_attributes do
      street_name     { Faker::Address.street_name }
      building_number { Faker::Address.building_number }
      city            { Faker::Address.city }
      postal_code     { Faker::Address.zip_code }
      state_code      { Faker::Address.state_abbr }
      country_code    { Faker::Address.country_code }
      latitude        { Faker::Address.latitude }
      longitude       { Faker::Address.longitude }
    end
  end
end
