class HashtagService
  def self.sync(post)
    return if post.content.blank?

    new_names = Hashtag.extract_names(post.content)
    current_names = post.hashtags.pluck(:name)

    to_add = new_names - current_names
    to_remove = current_names - new_names

    ActiveRecord::Base.transaction do
      if to_remove.any?
        hashtag_ids = Hashtag.where(name: to_remove).pluck(:id)
        post.post_hashtags.where(hashtag_id: hashtag_ids).destroy_all
      end

      if to_add.any?
        hashtags = Hashtag.find_or_create_by_names(to_add)
        hashtags.each { |hashtag| post.post_hashtags.create!(hashtag: hashtag) }
      end
    end
  end
end
