class NotificationService
  TEMPLATES = {
    'like'            => "%{actor} liked your post",
    'comment'         => "%{actor} commented on your post",
    'repost'          => "%{actor} reposted your post",
    'repost_comment'  => "%{actor} reposted your post with a comment",
    'follow'          => "%{actor} started following you",
    'follow_request'  => "%{actor} wants to follow you",
    'follow_accepted' => "%{actor} accepted your follow request",
    'mention'         => "%{actor} mentioned you"
  }.freeze

  def self.notify(recipient:, actor:, notifiable:, type:)
    return if recipient == actor

    Notification.create!(
      recipient: recipient,
      actor: actor,
      notifiable: notifiable,
      notification_type: type,
      content: TEMPLATES.fetch(type, "%{actor} interacted with you") % { actor: actor.username }
    )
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
