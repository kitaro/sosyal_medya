FactoryBot.define do
  factory :report do
    association :reporter, factory: :user
    association :reportable, factory: :post
    reason { 'spam' }
    status { 'pending' }
  end
end
