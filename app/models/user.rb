class User < ApplicationRecord
  has_secure_password

  # Associations
  has_one :user_profile, dependent: :destroy
  has_one :user_preference, dependent: :destroy
  has_one :user_stat, dependent: :destroy
  has_many :user_tokens, dependent: :destroy
  has_many :user_login_logs, dependent: :destroy

  has_many :posts, dependent: :destroy
  has_many :comments, dependent: :destroy
  has_many :likes, dependent: :destroy
  has_many :categories, dependent: :destroy
  has_many :reposts, dependent: :destroy
  has_many :bookmarks, dependent: :destroy

  # Followships
  has_many :followships_as_follower, class_name: 'Followship', foreign_key: 'follower_id', dependent: :destroy
  has_many :followships_as_followed, class_name: 'Followship', foreign_key: 'followed_id', dependent: :destroy
  
  has_many :following, through: :followships_as_follower, source: :followed
  has_many :followers, through: :followships_as_followed, source: :follower

  # Notifications
  has_many :notifications_received, class_name: 'Notification', foreign_key: 'recipient_id', dependent: :destroy
  has_many :notifications_sent, class_name: 'Notification', foreign_key: 'actor_id', dependent: :destroy

  # Validations
  validates :email, presence: true, uniqueness: { case_sensitive: false }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :username, presence: true, uniqueness: { case_sensitive: false }, length: { minimum: 3, maximum: 30 }, format: { with: /\A[a-zA-Z0-9_]+\z/, message: "only allows letters, numbers, and underscores" }
  validates :password, length: { minimum: 8, maximum: 72 },
                      format: { with: /(?=.*[a-z])(?=.*[A-Z])(?=.*\d)/,
                                message: "must include at least one lowercase letter, one uppercase letter, and one digit" },
                      if: :password_digest_changed?
  validates :account_status, inclusion: { in: %w[active suspended deleted] }

  # Callbacks
  after_create :create_associated_records

  # Scopes
  scope :active, -> { where(account_status: 'active') }
  scope :verified, -> { where(email_verified: true) }
  scope :unverified, -> { where(email_verified: false) }

  # Instance Methods
  def profile
    user_profile || build_user_profile
  end

  def preference
    user_preference || build_user_preference
  end

  def stat
    user_stat || create_user_stat!
  end

  def following?(other_user)
    followships_as_follower.exists?(followed_id: other_user.id, status: 'accepted')
  end

  def follow_requested?(other_user)
    followships_as_follower.exists?(followed_id: other_user.id, status: 'pending')
  end

  def follow!(other_user)
    return if self == other_user

    status = other_user.preference.profile_visibility == 'private' ? 'pending' : 'accepted'
    
    followships_as_follower.create!(
      followed_id: other_user.id,
      status: status
    )
  end

  def unfollow!(other_user)
    followships_as_follower.where(followed_id: other_user.id).destroy_all
  end

  def pending_follow_requests
    followships_as_followed.where(status: 'pending')
  end

  def unread_notifications_count
    notifications_received.where(read_at: nil).count
  end

  def bookmarked?(post)
    bookmarks.exists?(post_id: post.id)
  end

  def private_account?
    preference.profile_visibility == 'private'
  end

  # Admin check - implement based on your needs
  def admin?
    # Option 1: Check email domain
    # email.end_with?('@admin.example.com')

    # Option 2: Check for admin role (requires roles table)
    # roles.exists?(name: 'admin')

    # Option 3: Hardcoded admin emails (simple but not scalable)
    # ['admin@example.com', 'superadmin@example.com'].include?(email)

    # Option 4: Check boolean flag (add is_admin column to users table)
    # Migration needed: add_column :users, :is_admin, :boolean, default: false
    is_admin == true
  end

  private

  def create_associated_records
    create_user_profile! unless user_profile
    create_user_preference! unless user_preference
    create_user_stat! unless user_stat
  end
end
