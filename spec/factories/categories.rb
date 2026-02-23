FactoryBot.define do
  factory :category do
    sequence(:name) { |n| "Category #{n}" }
    sequence(:slug) { |n| "category-#{n}" }
    is_public { true }
    user { nil }

    trait :user_owned do
      association :user
    end

    trait :private do
      is_public { false }
    end
  end
end
