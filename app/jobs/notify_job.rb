class NotifyJob < ApplicationJob
  queue_as :default

  def perform(recipient_id:, actor_id:, notifiable_type:, notifiable_id:, type:)
    recipient = User.find_by(id: recipient_id)
    actor = User.find_by(id: actor_id)
    notifiable = notifiable_type.constantize.find_by(id: notifiable_id)
    return unless recipient && actor && notifiable

    NotificationService.notify(
      recipient: recipient,
      actor: actor,
      notifiable: notifiable,
      type: type
    )
  rescue => e
    Rails.logger.error "[NotifyJob] Failed: #{e.message}"
  end
end
