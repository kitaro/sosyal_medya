class Post < ApplicationRecord
  belongs_to :user
  belongs_to :primary_category, class_name: 'Category', counter_cache: :posts_count

  has_many :post_categories, dependent: :destroy
  has_many :categories, through: :post_categories
  has_many :post_hashtags, dependent: :destroy
  has_many :hashtags, through: :post_hashtags
  has_many :post_images, dependent: :destroy
  has_many :post_media, dependent: :destroy
  has_many :comments, dependent: :destroy
  has_many :likes, dependent: :destroy
  has_many :reposts, foreign_key: 'original_post_id'
  has_many :bookmarks, dependent: :destroy
  has_one :content_moderation, dependent: :destroy
  has_many :reports, as: :reportable, dependent: :destroy

  # Soft delete — silinen postlar default sorgulardan hariç
  default_scope { where(deleted_at: nil) }
  scope :with_deleted, -> { unscope(where: :deleted_at) }
  scope :only_deleted, -> { unscope(where: :deleted_at).where.not(deleted_at: nil) }

  validates :content, length: { maximum: 5000 }, allow_blank: true
  validates :visibility, inclusion: { in: %w[public followers private] }

  scope :pinned, -> { where.not(pinned_at: nil) }
  scope :from_active_users, -> { where(user_id: User.where(account_status: 'active').select(:id)) }
  scope :visible_to_public, -> { from_active_users.where(visibility: 'public') }
  scope :recent, -> { order(created_at: :desc) }
  scope :feed_includes, -> { includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile) }
  # ağırlık sistemi
  scope :engagement_score, -> {
    order(Arel.sql(
      "(likes_count * 1) +
        (comments_count * 2) +
        (reposts_count * 3) DESC"
    ))
  }
  # hafif bir zaman bonusu
  scope :discover_score, -> {
    order(Arel.sql(
      "(likes_count * 1) +
      (comments_count * 2) +
      (reposts_count * 3) +
      (CASE
          WHEN created_at > NOW() - INTERVAL '12 HOURS' THEN 10
          WHEN created_at > NOW() - INTERVAL '24 HOURS' THEN 5
          ELSE 0
        END) DESC"
    ))
  }
  # discover feed: son 7 günlük postlar
  scope :discover_window, -> { where('posts.created_at > ?', 7.days.ago) }
  # hafif rastgelelik katmak için
  scope :soft_random, -> { order(Arel.sql('RANDOM()')) }

  scope :visible_to_user, ->(user) {
    following_ids = Followship.where(follower_id: user.id, status: 'accepted').select(:followed_id)
    active_user_ids = User.where(account_status: 'active').select(:id)
    where(
      "(posts.user_id IN (?) OR posts.user_id = ?) AND (posts.visibility = 'public' OR posts.user_id = ? OR (posts.visibility = 'followers' AND posts.user_id IN (?)))",
      active_user_ids, user.id, user.id, following_ids
    )
  }

  # Belirli bir post sahibinin postlarını viewer perspektifinden filtrele
  scope :visible_posts_of, ->(owner, viewer) {
    if viewer&.id == owner.id
      all
    elsif viewer && Followship.where(follower_id: viewer.id, followed_id: owner.id, status: 'accepted').exists?
      where(visibility: %w[public followers])
    else
      visible_to_public
    end
  }
  before_create :assign_short_code
  after_create :increment_user_posts_count
  after_destroy :decrement_user_posts_count
  before_destroy :destroy_reposts_on_hard_delete

  before_validation :set_default_visibility, on: :create
  before_validation :ensure_primary_category, on: :create

  def self.find_by_short_code_or_id!(param)
    if param.to_s.match?(/\A\d+\z/)
      find(param)
    else
      where("LOWER(short_code) = LOWER(?)", param).first!
    end
  end

  # Check if user can view this post
  def visible_to?(viewer)
    return true if user_id == viewer&.id
    return false if viewer&.any_block_between?(user)
    return true if visibility == 'public'
    return false if visibility == 'private'

    # visibility == 'followers'
    viewer && Followship.where(follower_id: viewer.id, followed_id: user_id, status: 'accepted').exists?
  end

  def liked_by?(user)
    likes.exists?(user_id: user.id)
  end

  def bookmarked_by?(user)
    bookmarks.exists?(user_id: user.id)
  end

  def reposted_by?(user)
    reposts.exists?(user_id: user.id)
  end

  def pinned?
    pinned_at.present?
  end

  def pin!
    transaction do
      self.class.where(user_id: user_id).lock('FOR UPDATE').ids
      self.class.where(user_id: user_id).where.not(pinned_at: nil).update_all(pinned_at: nil)
      update!(pinned_at: Time.current)
    end
  end

  def unpin!
    update!(pinned_at: nil)
  end

  def soft_delete!
    transaction do
      update_columns(deleted_at: Time.current)
      user.stat.decrement_posts!
    end
  end

  def deleted?
    deleted_at.present?
  end

  def all_media
    images = post_images.map { |img| { type: 'image', data: img, position: img.position } }
    media = post_media.map { |m| { type: m.media_type, data: m, position: m.position } }
    (images + media).sort_by { |m| m[:position] }
  end

  private

  def increment_user_posts_count
    user.stat.increment_posts!
  end

  def decrement_user_posts_count
    user.stat.decrement_posts!
  end

  def destroy_reposts_on_hard_delete
    reposts.destroy_all
  end

  def assign_short_code
    length = 8
    10.times do
      self.short_code = SecureRandom.alphanumeric(length)
      return unless Post.where("LOWER(short_code) = LOWER(?)", short_code).exists?
    end
    self.short_code = SecureRandom.alphanumeric(length + 4)
  end

  def set_default_visibility
    self.visibility ||= "public"
  end

  def ensure_primary_category
    return if primary_category_id.present?

    category =
      Category.system_default.first ||
      Category.create!(
        name: "Genel",
        slug: "genel-#{SecureRandom.hex(4)}",
        is_public: true
      )

    self.primary_category = category
  end
end
