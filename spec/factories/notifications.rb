FactoryBot.define do
  factory :notification do
    association :recipient, factory: :user
    association :actor, factory: :user
    association :notifiable, factory: :post
    notification_type { 'like' }
    content { 'test notification' }
  end
end
