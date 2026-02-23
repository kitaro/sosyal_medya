FactoryBot.define do
  factory :user do
    sequence(:username) { |n| "user#{n}" }
    sequence(:email) { |n| "user#{n}@example.com" }
    password { 'Password1' }
    password_confirmation { 'Password1' }
    account_status { 'active' }
    email_verified { true }
    is_admin { false }

    trait :unverified do
      email_verified { false }
    end

    trait :suspended do
      account_status { 'suspended' }
      suspended_until { 7.days.from_now }
    end

    trait :suspended_expired do
      account_status { 'suspended' }
      suspended_until { 1.day.ago }
    end

    trait :deleted do
      account_status { 'deleted' }
    end

    trait :admin do
      is_admin { true }
    end

    trait :private_account do
      after(:create) do |user|
        user.preference.update!(profile_visibility: 'private')
      end
    end
  end
end
