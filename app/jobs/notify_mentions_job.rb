class NotifyMentionsJob < ApplicationJob
  queue_as :default

  def perform(text:, actor_id:, notifiable_type:, notifiable_id:, exclude_user_ids: [])
    actor = User.find_by(id: actor_id)
    notifiable = notifiable_type.constantize.find_by(id: notifiable_id)
    return unless actor && notifiable

    NotificationService.notify_mentions(
      text: text,
      actor: actor,
      notifiable: notifiable,
      exclude_user_ids: exclude_user_ids
    )
  rescue => e
    Rails.logger.error "[NotifyMentionsJob] Failed: #{e.message}"
  end
end
