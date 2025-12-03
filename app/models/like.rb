class Like < ApplicationRecord
  belongs_to :user
  belongs_to :post, counter_cache: true

  validates :user_id, uniqueness: { scope: :post_id, message: "already liked this post" }

  after_create :increment_likes_received_count
  after_destroy :decrement_likes_received_count

  private

  def increment_likes_received_count
    post.user.stat.increment!(:likes_received_count)
  end

  def decrement_likes_received_count
    post.user.stat.decrement!(:likes_received_count) if post.user.stat.likes_received_count > 0
  end
end
