class NotificationService
  TEMPLATES = {
    'like'            => "%{actor} liked your post",
    'comment'         => "%{actor} commented on your post",
    'repost'          => "%{actor} reposted your post",
    'repost_comment'  => "%{actor} reposted your post with a comment",
    'follow'          => "%{actor} started following you",
    'follow_request'  => "%{actor} wants to follow you",
    'follow_accepted' => "%{actor} accepted your follow request",
    'mention'         => "%{actor} mentioned you",
    'post_edited'     => "%{actor} edited a post you reposted",
    'post_deleted'    => "%{actor} deleted a post you reposted",
    'new_message'     => "%{actor} sent you a message",
    'content_moderated' => "Your post was removed for violating community guidelines",
    'content_warned'    => "You received a warning for violating community guidelines",
    'account_suspended' => "Your account has been suspended due to repeated violations",
    'domain_report_threshold' => "A domain has been reported by multiple users",
    'link_auto_removed'       => "A link has been automatically removed due to user reports"
  }.freeze

  ADMIN_TYPES = %w[content_warned account_suspended content_moderated domain_report_threshold link_auto_removed].freeze

  def self.notify(recipient:, actor:, notifiable:, type:)
    unless ADMIN_TYPES.include?(type)
      return if recipient == actor
      return if recipient.any_block_between?(actor)
      return unless recipient.preference.notify_enabled?(type)
    end

    Notification.create!(
      recipient: recipient,
      actor: actor,
      notifiable: notifiable,
      notification_type: type,
      content: TEMPLATES.fetch(type, "%{actor} interacted with you") % { actor: actor.username }
    )

    recipient.invalidate_unread_notifications_cache!
  end

  # Notify all users who reposted a post (for edit/delete events)
  def self.notify_reposters(post:, actor:, type:)
    reposter_ids = post.reposts.pluck(:user_id).uniq
    reposter_ids.delete(actor.id)
    return if reposter_ids.empty?

    User.where(id: reposter_ids).find_each do |reposter|
      notify(recipient: reposter, actor: actor, notifiable: post, type: type)
    end
  end

  # Parse @mentions from text and create notifications
  def self.notify_mentions(text:, actor:, notifiable:, exclude_user_ids: [])
    return if text.blank?

    usernames = text.scan(/@(\w{3,30})/).flatten.uniq
    return if usernames.empty?

    users = User.where(username: usernames).where.not(id: [actor.id] + exclude_user_ids)
    users.includes(:user_preference).each do |user|
      next unless user.preference.allow_tagging

      notify(recipient: user, actor: actor, notifiable: notifiable, type: 'mention')
    end
  end
end
