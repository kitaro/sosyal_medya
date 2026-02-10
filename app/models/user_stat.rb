class UserStat < ApplicationRecord
  belongs_to :user

  # Validations
  validates :followers_count, :following_count, :posts_count, :likes_received_count, 
            :comments_received_count, :reposts_received_count, :sign_in_count,
            numericality: { greater_than_or_equal_to: 0 }

  # Methods
  def increment_followers!
    increment!(:followers_count)
  end

  def decrement_followers!
    decrement!(:followers_count) if followers_count > 0
  end

  def increment_following!
    increment!(:following_count)
  end

  def decrement_following!
    decrement!(:following_count) if following_count > 0
  end

  def increment_posts!
    increment!(:posts_count)
  end

  def decrement_posts!
    decrement!(:posts_count) if posts_count > 0
  end

  def recalculate!
    update!(
      followers_count: user.followships_as_followed.accepted.count,
      following_count: user.followships_as_follower.accepted.count,
      posts_count: user.posts.count,
      likes_received_count: Like.where(post_id: user.posts.select(:id)).count,
      comments_received_count: Comment.where(post_id: user.posts.select(:id)).count,
      reposts_received_count: Repost.where(original_post_id: user.posts.select(:id)).count
    )
  end

  def self.recalculate_all!
    User.find_each { |u| u.stat.recalculate! }
  end

  def record_sign_in(ip_address)
    update!(
      sign_in_count: sign_in_count + 1,
      last_sign_in_at: Time.current,
      last_sign_in_ip: ip_address,
      last_activity_at: Time.current
    )
  end

  def update_activity!
    update!(last_activity_at: Time.current)
  end
end
