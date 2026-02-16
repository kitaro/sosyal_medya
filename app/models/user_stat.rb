class UserStat < ApplicationRecord
  belongs_to :user

  # Validations
  validates :followers_count, :following_count, :posts_count, :likes_received_count,
            :comments_received_count, :reposts_received_count, :bookmarks_received_count,
            :sign_in_count,
            numericality: { greater_than_or_equal_to: 0 }

  COUNTER_COLUMNS = %w[
    followers_count following_count posts_count
    likes_received_count comments_received_count reposts_received_count
    bookmarks_received_count
  ].freeze

  # Genel atomik increment/decrement — diger modeller icin (Like, Comment, Repost)
  def atomic_increment!(column)
    raise ArgumentError, "Invalid counter: #{column}" unless COUNTER_COLUMNS.include?(column.to_s)

    self.class.where(id: id).update_all("#{column} = #{column} + 1")
  end

  def atomic_decrement!(column)
    raise ArgumentError, "Invalid counter: #{column}" unless COUNTER_COLUMNS.include?(column.to_s)

    self.class.where(id: id).update_all("#{column} = GREATEST(#{column} - 1, 0)")
  end

  # Ozel atomik metodlar
  def increment_followers!
    self.class.where(id: id).update_all("followers_count = followers_count + 1")
  end

  def decrement_followers!
    self.class.where(id: id).update_all("followers_count = GREATEST(followers_count - 1, 0)")
  end

  def increment_following!
    self.class.where(id: id).update_all("following_count = following_count + 1")
  end

  def decrement_following!
    self.class.where(id: id).update_all("following_count = GREATEST(following_count - 1, 0)")
  end

  def increment_posts!
    self.class.where(id: id).update_all("posts_count = posts_count + 1")
  end

  def decrement_posts!
    self.class.where(id: id).update_all("posts_count = GREATEST(posts_count - 1, 0)")
  end

  def recalculate!
    post_ids = user.posts.select(:id)
    update!(
      followers_count: user.followships_as_followed.accepted.count,
      following_count: user.followships_as_follower.accepted.count,
      posts_count: user.posts.count,
      likes_received_count: Like.where(post_id: post_ids).count,
      comments_received_count: Comment.where(post_id: post_ids).count,
      reposts_received_count: Repost.where(original_post_id: post_ids).count,
      bookmarks_received_count: Bookmark.where(post_id: post_ids).count
    )
  end

  def self.recalculate_all!
    User.find_each { |u| u.stat.recalculate! }
  end

  def record_sign_in(ip_address)
    self.class.where(id: id).update_all([
      "sign_in_count = sign_in_count + 1, last_sign_in_at = ?, last_sign_in_ip = ?, last_activity_at = ?",
      Time.current, ip_address, Time.current
    ])
  end

  def update_activity!
    update!(last_activity_at: Time.current)
  end
end
