class Followship < ApplicationRecord
  belongs_to :follower, class_name: 'User'
  belongs_to :followed, class_name: 'User'

  validates :follower_id, uniqueness: { scope: :followed_id, message: "already following this user" }
  validates :status, inclusion: { in: %w[pending accepted rejected] }
  validate :cannot_follow_self

  # Kullanıcı aynı kişiyi çok hızlı takip edemesin
  validate :follow_cooldown, on: :create

  scope :accepted, -> { where(status: 'accepted') }
  scope :pending, -> { where(status: 'pending') }
  scope :rejected, -> { where(status: 'rejected') }

  after_create_commit  :on_create_counts
  after_update_commit  :on_update_counts
  after_destroy_commit :on_destroy_counts

  def accept!
    update!(status: 'accepted')
  end

  def reject!
    update!(status: 'rejected')
  end

  def pending?
    status == 'pending'
  end

  def accepted?
    status == 'accepted'
  end

  def rejected?
    status == 'rejected'
  end

  private

  def follow_cooldown
    last_follow = Followship.where(follower_id: follower_id, followed_id: followed_id)
                            .where("created_at > ?", 5.seconds.ago)
                            .exists?
    errors.add(:base, "Too fast. Wait a moment before following again") if last_follow
  end

  def cannot_follow_self
    errors.add(:follower_id, "cannot follow yourself") if follower_id == followed_id
  end

  def on_create_counts
    return unless status == 'accepted'
    followed.stat.increment_followers!
    follower.stat.increment_following!
  end

  def on_update_counts
    return unless saved_change_to_status?
    if status == 'accepted'
      followed.stat.increment_followers!
      follower.stat.increment_following!
    elsif status_before_last_save == 'accepted'
      followed.stat.decrement_followers!
      follower.stat.decrement_following!
    end
  end

  def on_destroy_counts
    return unless status == 'accepted'
    followed.stat.decrement_followers!
    follower.stat.decrement_following!
  end
end
