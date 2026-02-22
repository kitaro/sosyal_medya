class NotifyRepostersJob < ApplicationJob
  queue_as :default

  def perform(post_id:, actor_id:, type:)
    post = Post.with_deleted.find_by(id: post_id)
    actor = User.find_by(id: actor_id)
    return unless post && actor

    NotificationService.notify_reposters(post: post, actor: actor, type: type)
  rescue => e
    Rails.logger.error "[NotifyRepostersJob] Failed: #{e.message}"
  end
end
