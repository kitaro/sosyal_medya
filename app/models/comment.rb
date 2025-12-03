class Comment < ApplicationRecord
  belongs_to :user
  belongs_to :post, counter_cache: true

  validates :content, presence: true, length: { minimum: 1, maximum: 1000 }

  scope :recent, -> { order(created_at: :desc) }

  after_create :increment_comments_received_count
  after_destroy :decrement_comments_received_count

  private

  def increment_comments_received_count
    post.user.stat.increment!(:comments_received_count)
  end

  def decrement_comments_received_count
    post.user.stat.decrement!(:comments_received_count) if post.user.stat.comments_received_count > 0
  end
end
