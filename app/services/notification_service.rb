class NotificationService
  TEMPLATES = {
    'like'            => "%{actor} liked your post",
    'comment'         => "%{actor} commented on your post",
    'repost'          => "%{actor} reposted your post",
    'repost_comment'  => "%{actor} reposted your post with a comment",
    'follow'          => "%{actor} started following you",
    'follow_request'  => "%{actor} wants to follow you",
    'follow_accepted' => "%{actor} accepted your follow request"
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
end
