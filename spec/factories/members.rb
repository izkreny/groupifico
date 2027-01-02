FactoryBot.define do
  factory :member, aliases: [ :creator, :manager ] do
    user
    group
    # A member made outside any request records their own first status change, as a link joiner does.
    status_updater { instance }

    trait :with_all_attributes do
      user factory: %i[user with_full_profile]
      group factory: %i[group with_all_attributes]
    end

    trait :active do
      status { :active }
    end

    trait :paused do
      status { :paused }
    end

    trait :inactive do
      status { :inactive }
    end

    trait :invited do
      status { :invited }
    end

    # WHY: a drawn status is for the seeds, never a spec, where chance would decide the outcome.
    trait :any_status do
      status { %i[ active active active active active active paused inactive ].sample } # Rig the odds for :active 🎲
    end

    # One trait per role in Role::NAMES, because a spec that names the capability it is proving
    # reads better than one assembling a roles array inline. A member holding several roles builds
    # its own array, which is rare enough not to earn a trait of its own.
    trait :owner do
      roles { [ build(:role, name: "owner") ] }
    end

    trait :administrator do
      roles { [ build(:role, name: "administrator") ] }
    end

    trait :events_administrator do
      roles { [ build(:role, name: "events_administrator") ] }
    end

    trait :members_administrator do
      roles { [ build(:role, name: "members_administrator") ] }
    end
  end
end
