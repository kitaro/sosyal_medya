class Comment < ApplicationRecord
  include UserStatCountable

  belongs_to :user
  belongs_to :post, counter_cache: true

  has_many :reports, as: :reportable, dependent: :destroy

  validates :content, presence: true, length: { minimum: 1, maximum: 1000 }

  scope :recent, -> { order(created_at: :desc) }

  counts_user_stat :comments_received_count
end
