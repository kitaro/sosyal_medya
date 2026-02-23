FactoryBot.define do
  factory :followship do
    association :follower, factory: :user
    association :followed, factory: :user
    status { 'accepted' }

    trait :pending do
      status { 'pending' }
    end

    trait :rejected do
      status { 'rejected' }
    end
  end
end
