FactoryBot.define do
  factory :comment do
    association :user
    association :post
    content { 'Test comment' }
  end
end
