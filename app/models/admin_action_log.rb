class AdminActionLog < ApplicationRecord
  belongs_to :admin_user, class_name: 'User'

  validates :action, presence: true

  scope :recent, -> { order(created_at: :desc) }
end
