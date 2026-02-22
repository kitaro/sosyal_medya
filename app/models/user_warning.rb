class UserWarning < ApplicationRecord
  belongs_to :user, counter_cache: :warnings_count
  belongs_to :warned_by, class_name: 'User'
  belongs_to :reportable, polymorphic: true, optional: true

  REASONS = Report::REASONS
  WARNING_WINDOW = 30.days

  # Graduated suspension: 3 → 7 days, 6 → 30 days, 9+ → permanent
  SUSPENSION_TIERS = [
    { threshold: 9, duration: nil },
    { threshold: 6, duration: 30.days },
    { threshold: 3, duration: 7.days }
  ].freeze

  validates :reason, inclusion: { in: REASONS }

  after_create :notify_user
  after_create :check_auto_suspend

  private

  def notify_user
    NotificationService.notify(
      recipient: user,
      actor: warned_by,
      notifiable: reportable || self,
      type: 'content_warned'
    )
  end

  def check_auto_suspend
    return unless user.reload.active?

    recent_count = user.warnings.where('created_at > ?', WARNING_WINDOW.ago).count
    tier = SUSPENSION_TIERS.find { |t| recent_count >= t[:threshold] }
    return unless tier

    user.update!(
      account_status: :suspended,
      suspended_until: tier[:duration] ? Time.current + tier[:duration] : nil
    )

    NotificationService.notify(
      recipient: user,
      actor: warned_by,
      notifiable: self,
      type: 'account_suspended'
    )
  end
end
