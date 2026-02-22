class Like < ApplicationRecord
  include UserStatCountable

  belongs_to :user
  belongs_to :post, counter_cache: true

  validates :user_id, uniqueness: { scope: :post_id, message: "already liked this post" }

  counts_user_stat :likes_received_count
end
