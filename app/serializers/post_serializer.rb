module PostSerializer
  private

  def serialize_post(post, include_visibility: false, include_reposts_count: false,
                     include_category: false, include_media: false, detailed_media: false,
                     include_all_categories: false, include_current_user_state: false,
                     liked_post_ids: nil, bookmarked_post_ids: nil, reposted_post_ids: nil)
    data = {
      id: post.id,
      content: post.content,
      likes_count: post.likes_count,
      comments_count: post.comments_count,
      created_at: post.created_at,
      user: serialize_user_mini(post.user)
    }

    data[:visibility] = post.visibility if include_visibility
    data[:reposts_count] = post.reposts_count if include_reposts_count

    if include_category && post.primary_category
      data[:primary_category] = serialize_category_compact(post.primary_category)
    end

    if include_media
      if detailed_media
        data[:images] = post.post_images.map { |img| { url: img.image_url, position: img.position } }
        data[:media] = post.post_media.map { |m| { type: m.media_type, url: m.media_url, data: m.media_data } }
      else
        data[:images] = post.post_images.map { |img| { url: img.image_url } }
        data[:media] = post.post_media.map { |m| { type: m.media_type, url: m.media_url } }
      end
    end

    if liked_post_ids
      data[:liked_by_current_user] = liked_post_ids.include?(post.id)
    elsif include_current_user_state && current_user
      data[:liked_by_current_user] = post.liked_by?(current_user)
    end

    if bookmarked_post_ids
      data[:bookmarked_by_current_user] = bookmarked_post_ids.include?(post.id)
    elsif include_current_user_state && current_user
      data[:bookmarked_by_current_user] = post.bookmarked_by?(current_user)
    end

    if reposted_post_ids
      data[:reposted_by_current_user] = reposted_post_ids.key?(post.id)
      data[:current_user_repost_id] = reposted_post_ids[post.id]
    elsif include_current_user_state && current_user
      data[:reposted_by_current_user] = post.reposted_by?(current_user)
      data[:current_user_repost_id] = post.reposts.find_by(user_id: current_user.id)&.id
    end

    if include_all_categories
      data[:categories] = post.categories.map { |c| { id: c.id, name: c.name } }
    end

    data
  end

  # Batch preload: liked/bookmarked/reposted durumlarini 3 sorguya indir
  def preload_current_user_state(posts, user)
    return [Set.new, Set.new, {}] unless user
    post_ids = posts.map(&:id)
    preload_current_user_state_from_ids(post_ids, user)
  end

  def preload_current_user_state_from_ids(post_ids, user)
    return [Set.new, Set.new, {}] unless user
    liked = Like.where(user_id: user.id, post_id: post_ids).pluck(:post_id).to_set
    bookmarked = Bookmark.where(user_id: user.id, post_id: post_ids).pluck(:post_id).to_set
    reposted = Repost.where(user_id: user.id, original_post_id: post_ids).pluck(:original_post_id, :id).to_h
    [liked, bookmarked, reposted]
  end
end
