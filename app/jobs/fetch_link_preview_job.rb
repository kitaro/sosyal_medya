class FetchLinkPreviewJob < ApplicationJob
  queue_as :default

  def perform(post_id, url)
    post = Post.find_by(id: post_id)
    return unless post
    return if post.post_media.links.exists?

    data = LinkPreviewService.fetch(url)
    return unless data && data[:title].present?

    post.post_media.create!(
      media_type: 'link',
      media_url: url,
      media_data: data,
      position: 0
    )
  rescue => e
    Rails.logger.error "[LinkPreview] Post ##{post_id} failed: #{e.message}"
  end
end
