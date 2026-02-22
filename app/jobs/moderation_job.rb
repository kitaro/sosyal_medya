class ModerationJob < ApplicationJob
  queue_as :default

  def perform(post_id)
    post = Post.with_deleted.find_by(id: post_id)
    return unless post
    return if post.deleted?

    ContentModerationService.new(post).check!
  rescue => e
    Rails.logger.error "[Moderation] Post ##{post_id} check failed: #{e.message}"
  end
end
