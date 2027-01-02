FactoryBot.define do
  factory :registration do
    event
    member

    trait :with_all_attributes do
      transient do
        address { association :address, :with_all_attributes }
        group   { association :group,   :with_all_attributes, address: }
      end

      member { association :member, :with_all_attributes, group: }
      event  { association :event,  :with_all_attributes, group:, address:, creator: member }
    end
  end
end
