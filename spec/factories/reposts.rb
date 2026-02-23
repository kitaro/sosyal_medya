FactoryBot.define do
  factory :repost do
    association :user
    association :original_post, factory: :post

    trait :with_comment do
      comment { 'Great post!' }
    end
  end
end
