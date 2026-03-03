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
  has_many :username_histories, dependent: :destroy

  # Conversations / DM
  has_many :conversation_participants, dependent: :destroy
  has_many :conversations, through: :conversation_participants
  has_many :sent_messages, class_name: 'Message', foreign_key: :sender_id, dependent: :destroy

  # Followships
  has_many :followships_as_follower, class_name: 'Followship', foreign_key: 'follower_id', dependent: :destroy
  has_many :followships_as_followed, class_name: 'Followship', foreign_key: 'followed_id', dependent: :destroy
  
  has_many :following, through: :followships_as_follower, source: :followed
  has_many :followers, through: :followships_as_followed, source: :follower

  # Blocks
  has_many :blocks_as_blocker, class_name: 'Block', foreign_key: 'blocker_id', dependent: :destroy
  has_many :blocks_as_blocked, class_name: 'Block', foreign_key: 'blocked_id', dependent: :destroy
  has_many :blocked_users, through: :blocks_as_blocker, source: :blocked

  # Notifications
  has_many :notifications_received, class_name: 'Notification', foreign_key: 'recipient_id', dependent: :destroy
  has_many :notifications_sent, class_name: 'Notification', foreign_key: 'actor_id', dependent: :destroy
  has_many :reports, as: :reportable, dependent: :destroy
  has_many :submitted_reports, class_name: 'Report', foreign_key: 'reporter_id', dependent: :destroy
  has_many :link_reports, foreign_key: :reporter_id, dependent: :destroy
  has_many :warnings, class_name: 'UserWarning', dependent: :destroy

  # Validations
  validates :email, presence: true, uniqueness: { case_sensitive: false }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :username, presence: true, uniqueness: { case_sensitive: false }, length: { minimum: 3, maximum: 30 }, format: { with: /\A[a-zA-Z0-9_]+\z/, message: :username_format }
  validates :password, length: { minimum: 8, maximum: 72 },
                      format: { with: /(?=.*[a-z])(?=.*[A-Z])(?=.*\d)/,
                                message: :password_format },
                      if: :password_digest_changed?
  validates :account_status, inclusion: { in: %w[active suspended deleted] }
  validate :username_change_cooldown, if: :username_changed_on_existing_record?
  validate :username_not_reserved_by_others, if: :username_changed_on_existing_record?
  validate :username_not_reserved_on_create, on: :create

  # Callbacks
  after_create :create_associated_records

  # Scopes
  scope :active, -> { where(account_status: 'active') }
  scope :verified, -> { where(email_verified: true) }
  scope :unverified, -> { where(email_verified: false) }

  def self.find_by_username_or_id!(param)
    if param.to_s.match?(/\A\d+\z/)
      find(param)
    else
      find_by!(username: param)
    end
  end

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

  def blocked?(other_user)
    blocks_as_blocker.exists?(blocked_id: other_user.id)
  end

  def blocked_by?(other_user)
    blocks_as_blocked.exists?(blocker_id: other_user.id)
  end

  def any_block_between?(other_user)
    blocked?(other_user) || blocked_by?(other_user)
  end

  def blocked_user_ids
    Rails.cache.fetch("user:#{id}:blocked_ids", expires_in: 5.minutes) do
      Block.where("blocker_id = :id OR blocked_id = :id", id: id)
           .pluck(:blocker_id, :blocked_id)
           .flatten
           .reject { |uid| uid == id }
           .uniq
    end
  end

  def invalidate_blocked_ids_cache!
    Rails.cache.delete("user:#{id}:blocked_ids")
  end

  def unread_notifications_count
    Rails.cache.fetch("user:#{id}:unread_notif_count", expires_in: 2.minutes) do
      notifications_received.joins(:actor).where(users: { account_status: 'active' }).where(read_at: nil).count
    end
  end

  def invalidate_unread_notifications_cache!
    Rails.cache.delete("user:#{id}:unread_notif_count")
  end

  def bookmarked?(post)
    bookmarks.exists?(post_id: post.id)
  end

  def private_account?
    preference.profile_visibility == 'private'
  end

  def can_change_username?
    username_change_info[:can_change]
  end

  def next_username_change_date
    username_change_info[:next_change_date]
  end

  def username_change_info
    @_username_change_info ||= begin
      last_change = UsernameHistory.last_change_for_user(id)
      if last_change.nil?
        { can_change: true, next_change_date: nil }
      else
        eligible = last_change.changed_at + 30.days
        {
          can_change: last_change.changed_at <= 30.days.ago,
          next_change_date: eligible > Time.current ? eligible : nil
        }
      end
    end
  end

  def change_username!(new_username, ip_address: nil)
    old_username = username

    transaction do
      update!(username: new_username)

      username_histories.create!(
        old_username: old_username,
        new_username: new_username,
        changed_at: Time.current,
        reserved_until: 90.days.from_now,
        changed_ip_address: ip_address
      )
    end

    @_username_change_info = nil
  end

  def active?
    account_status == 'active'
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

  def username_changed_on_existing_record?
    persisted? && username_changed?
  end

  def username_change_cooldown
    unless can_change_username?
      next_date = next_username_change_date
      errors.add(:username, "can only be changed once every 30 days. Next change available: #{next_date&.strftime('%B %d, %Y')}")
    end
  end

  def username_not_reserved_by_others
    if UsernameHistory.username_reserved?(username) && !UsernameHistory.reserved_by_user?(username, id)
      errors.add(:username, "is currently reserved and unavailable")
    end
  end

  def username_not_reserved_on_create
    return if username.blank?

    if UsernameHistory.username_reserved?(username)
      errors.add(:username, "is currently unavailable")
    end
  end
end
