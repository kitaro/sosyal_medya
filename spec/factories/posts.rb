FactoryBot.define do
  factory :post do
    association :user
    association :primary_category, factory: :category
    content { 'Test post content' }
    visibility { 'public' }

    trait :followers_only do
      visibility { 'followers' }
    end

    trait :private do
      visibility { 'private' }
    end
  end
end
