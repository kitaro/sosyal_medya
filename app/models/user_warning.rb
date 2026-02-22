class UserWarning < ApplicationRecord
  belongs_to :user, counter_cache: :warnings_count
  belongs_to :warned_by, class_name: 'User'
  belongs_to :reportable, polymorphic: true, optional: true

  REASONS = Report::REASONS
  SUSPENSION_THRESHOLD = 3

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
    return unless user.reload.warnings_count >= SUSPENSION_THRESHOLD
    return unless user.active?

    user.update!(account_status: :suspended)

    NotificationService.notify(
      recipient: user,
      actor: warned_by,
      notifiable: self,
      type: 'account_suspended'
    )
  end
end
