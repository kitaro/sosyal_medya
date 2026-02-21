class Repost < ApplicationRecord
  belongs_to :user
  belongs_to :original_post, class_name: 'Post', counter_cache: :reposts_count

  validates :user_id, uniqueness: { scope: :original_post_id, message: "already reposted this post" }
  validates :comment, length: { maximum: 500 }, allow_nil: true
  validate :cannot_repost_own_post

  scope :simple, -> { where(comment: nil) }
  scope :with_comment, -> { where.not(comment: nil) }
  scope :recent, -> { order(created_at: :desc) }

  after_create :increment_reposts_received_count
  after_destroy :decrement_reposts_received_count

  def simple_repost?
    comment.blank?
  end

  def quote_repost?
    comment.present?
  end

  private

  def cannot_repost_own_post
    errors.add(:original_post_id, "cannot repost your own post") if user_id == original_post&.user_id
  end

  def increment_reposts_received_count
    Post.unscoped.find(original_post_id).user.stat.atomic_increment!(:reposts_received_count)
  end

  def decrement_reposts_received_count
    post = Post.unscoped.find_by(id: original_post_id)
    post&.user&.stat&.atomic_decrement!(:reposts_received_count)
  end
end
