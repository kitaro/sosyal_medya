class UserPreference < ApplicationRecord
  belongs_to :user

  NOTIFICATION_CATEGORY_MAP = {
    'like'            => 'likes',
    'comment'         => 'comments',
    'follow'          => 'follows',
    'follow_request'  => 'follows',
    'follow_accepted' => 'follows',
    'repost'          => 'reposts',
    'repost_comment'  => 'reposts',
    'post_edited'     => 'reposts',
    'post_deleted'    => 'reposts',
    'new_message'     => 'messages',
  }.freeze

  validates :timezone, presence: true
  validates :locale, presence: true, inclusion: { in: %w[en tr de es fr] }
  validates :theme, inclusion: { in: %w[light dark auto] }
  validates :profile_visibility, inclusion: { in: %w[public private] }
  validates :allow_dms_from, inclusion: { in: %w[everyone following nobody] }

  # Default values are set in migration, but we can also set them here
  after_initialize :set_defaults, if: :new_record?

  def notify_enabled?(notification_type)
    category = NOTIFICATION_CATEGORY_MAP[notification_type]
    return true unless category

    settings = notification_settings || {}
    settings.fetch(category, true)
  end

  private

  def set_defaults
    self.timezone ||= 'UTC'
    self.locale ||= 'en'
    self.theme ||= 'light'
    self.profile_visibility ||= 'public'
    self.allow_dms_from ||= 'everyone'
    self.email_notifications = true if email_notifications.nil?
    self.push_notifications = true if push_notifications.nil?
    self.sms_notifications = false if sms_notifications.nil?
    self.show_online_status = true if show_online_status.nil?
    self.allow_tagging = true if allow_tagging.nil?
    self.show_read_receipts = true if show_read_receipts.nil?
    self.show_typing_indicator = true if show_typing_indicator.nil?
  end
end
