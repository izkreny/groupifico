FactoryBot.define do
  factory :sign_up do
    # Both domain columns are constrained and both are read by assertions - the confirmation page
    # names them - so both carry sequences rather than Faker, per `.agents/testing.md`.
    sequence(:email)      { |n| "starter.#{n}@example.com" }
    sequence(:group_name) { |n| "Chamber Choir #{n}" }
    sequence(:token_digest) { |n| SignUp.digest("sign-up-token-#{n}") }
    expires_at { SignUp::EXPIRES_IN.from_now }
  end
end
