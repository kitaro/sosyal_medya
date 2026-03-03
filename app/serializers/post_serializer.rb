module PostSerializer
  private

  def serialize_post(post, include_visibility: false, include_reposts_count: false,
                     include_category: false, include_media: false, detailed_media: false,
                     include_all_categories: false, include_current_user_state: false,
                     include_views_count: false,
                     liked_post_ids: nil, bookmarked_post_ids: nil, reposted_post_ids: nil,
                     preview_comments_map: nil, broken_url_set: nil)
    data = {
      id: post.id,
      short_code: post.short_code,
      content: post.content,
      likes_count: post.likes_count,
      comments_count: post.comments_count,
      created_at: post.created_at,
      updated_at: post.updated_at,
      is_edited: post.is_edited,
      user: serialize_user_mini(post.user)
    }

    data[:visibility] = post.visibility if include_visibility
    data[:reposts_count] = post.reposts_count if include_reposts_count
    data[:views_count] = post.views_count if include_views_count

    if include_category && post.primary_category
      data[:primary_category] = serialize_category_compact(post.primary_category)
      data[:categories] = post.categories.select { |c| c.user_id.nil? || c.is_public }.map { |c| serialize_category_compact(c) }
    end

    if include_media
      active_media = post.post_media.reject(&:removed?)
      if detailed_media
        data[:images] = post.post_images.map { |img| { url: img.image_url, position: img.position } }
        data[:media] = active_media.map { |m| { type: m.media_type, url: m.media_url, data: m.media_data } }
      else
        data[:images] = post.post_images.map { |img| { url: img.image_url } }
        data[:media] = active_media.map { |m| { type: m.media_type, url: m.media_url, data: m.media_data } }
      end
    end

    link_media = post.post_media.find { |m| m.link? && !m.removed? }
    if link_media
      data[:link_preview] = (link_media.media_data || {}).merge('url' => link_media.media_url)
    end

    removed_urls = removed_link_urls(post)
    data[:removed_link_urls] = removed_urls if removed_urls.present?

    broken_urls = broken_link_urls(post, broken_url_set)
    data[:broken_link_urls] = broken_urls if broken_urls.present?

    suspicious_urls = suspicious_link_urls(post)
    data[:suspicious_link_urls] = suspicious_urls if suspicious_urls.present?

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
      data[:categories] = post.categories.select { |c| c.user_id.nil? || c.is_public }.map { |c| serialize_category_compact(c) }
    end

    if preview_comments_map
      comments = preview_comments_map[post.id] || []
      data[:preview_comments] = comments.map { |c| serialize_comment_mini(c) }
    end

    data[:pinned_at] = post.pinned_at
    data[:is_owner] = (current_user&.id == post.user_id) if current_user

    data
  end

  # Feed/profil satırlarını serialize et (UNION ALL sonuçları için)
  # post: Post AR nesnesi, row: feed_rows hash'i
  # liked_ids/bookmarked_ids/reposted_ids: preload edilmiş Set/Hash
  # following_ids: opsiyonel, feed'de is_following göstermek için
  def serialize_feed_row(post, row, liked_ids:, bookmarked_ids:, reposted_ids:, following_ids: nil, preview_comments_map: nil, broken_url_set: nil)
    user_data = {
      id: post.user.id,
      username: post.user.username,
      avatar_url: post.user.user_profile&.avatar_url
    }
    user_data[:is_following] = following_ids.include?(post.user_id) if following_ids

    data = {
      id: post.id,
      short_code: post.short_code,
      content: post.content,
      likes_count: post.likes_count,
      comments_count: post.comments_count,
      reposts_count: post.reposts_count,
      created_at: post.created_at,
      updated_at: post.updated_at,
      is_edited: post.is_edited,
      user: user_data,
      visibility: post.visibility,
      liked_by_current_user: liked_ids.include?(post.id),
      bookmarked_by_current_user: bookmarked_ids.include?(post.id),
      reposted_by_current_user: reposted_ids.key?(post.id),
      current_user_repost_id: reposted_ids[post.id],
      images: post.post_images.map { |img| { url: img.image_url } },
      primary_category: post.primary_category ? serialize_category_compact(post.primary_category) : nil,
      categories: post.categories.select { |c| c.user_id.nil? || c.is_public }.map { |c| serialize_category_compact(c) },
      feed_item_key: row['repost_user_id'].present? ? "repost-#{row['repost_user_id']}-#{post.id}" : "post-#{post.id}"
    }

    link_media = post.post_media.find { |m| m.link? && !m.removed? }
    if link_media
      data[:link_preview] = (link_media.media_data || {}).merge('url' => link_media.media_url)
    end

    removed_urls = removed_link_urls(post)
    data[:removed_link_urls] = removed_urls if removed_urls.present?

    broken_urls = broken_link_urls(post, broken_url_set)
    data[:broken_link_urls] = broken_urls if broken_urls.present?

    suspicious_urls = suspicious_link_urls(post)
    data[:suspicious_link_urls] = suspicious_urls if suspicious_urls.present?

    if row['repost_user_id'].present?
      repost_user_id = row['repost_user_id'].to_i
      data[:reposted_by] = row['repost_username']
      data[:reposted_by_id] = repost_user_id
      data[:reposted_at] = row['feed_time']
      data[:repost_comment] = row['repost_comment'] if row['repost_comment'].present?
      data[:is_repost_owner] = (current_user&.id == repost_user_id) if current_user
      data[:repost_id] = row['repost_id'].to_i if row['repost_id'].present?

      if post.deleted?
        # Soft-deleted post — repost kartında "silindi" placeholder'ı
        data[:is_deleted] = true
        data[:content] = nil
        data[:images] = []
      elsif !repost_visible_to_current_user?(post, following_ids)
        # Repost edilen post, current_user tarafından görüntülenemiyorsa içeriği gizle
        data[:restricted] = true
        data[:restriction_reason] = post.visibility
        data[:content] = nil
        data[:images] = []
      end
    end

    if preview_comments_map
      comments = preview_comments_map[post.id] || []
      data[:preview_comments] = comments.map { |c| serialize_comment_mini(c) }
    end

    data[:pinned_at] = post.pinned_at
    data[:is_owner] = (current_user&.id == post.user_id) if current_user

    data
  end

  # Feed row'larından post'ları toplu yükle
  def load_posts_from_feed_rows(feed_rows)
    post_ids = feed_rows.map { |r| r['post_id'] }.uniq
    posts_map = Post.with_deleted
                    .includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile)
                    .where(id: post_ids)
                    .index_by(&:id)
    [post_ids, posts_map]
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

  def preload_preview_comments(post_ids)
    return {} if post_ids.blank?

    # Window function ile post başına en fazla 2 yorum çek (N+1 önleme)
    ranked_sql = Comment.joins(:user)
                        .where(post_id: post_ids, users: { account_status: 'active' })
                        .select('comments.id, comments.post_id,
                                 ROW_NUMBER() OVER (PARTITION BY comments.post_id ORDER BY comments.created_at DESC) AS rn')
                        .to_sql

    comment_ids = ActiveRecord::Base.connection
                    .select_all("SELECT id FROM (#{ranked_sql}) ranked WHERE rn <= 2")
                    .map { |r| r['id'] }

    return {} if comment_ids.empty?

    Comment.where(id: comment_ids).includes(:user).order(created_at: :asc).group_by(&:post_id)
  end

  # N+1 olmadan repost visibility kontrolü (following_ids preloaded Set)
  def repost_visible_to_current_user?(post, following_ids)
    return true if current_user&.id == post.user_id
    return true if post.visibility == 'public'
    return false if post.visibility == 'private'
    # followers visibility — preloaded set ile kontrol
    following_ids&.include?(post.user_id) || false
  end

  # current_user'ın takip ettiği kullanıcı ID'lerini preload et
  def preload_following_ids(user)
    return Set.new unless user
    Followship.where(follower_id: user.id, status: 'accepted').pluck(:followed_id).to_set
  end

  # Kaldırılmış link URL'lerini döndür (frontend plain text + uyarı ikonu gösterecek)
  def removed_link_urls(post)
    post.post_media
        .select { |m| m.link? && m.removed? }
        .filter_map { |m| m.media_url.presence }
  end

  # Tüm postların kırık link URL'lerini tek sorguda preload et (N+1 önleme)
  def preload_broken_urls(posts)
    all_active_urls = posts.flat_map { |p|
      p.post_media.select { |m| m.link? && !m.removed? }.filter_map { |m| m.media_url.presence }
    }.uniq
    return Set.new if all_active_urls.empty?

    LinkHealthCheck.where(url: all_active_urls, healthy: false).pluck(:url).to_set
  end

  # Şüpheli (suspicious) link URL'lerini döndür — in-memory, preloaded post_media üzerinden
  def suspicious_link_urls(post)
    post.post_media
        .select { |m| m.link? && !m.removed? && m.suspicious? }
        .filter_map { |m| m.media_url.presence }
  end

  # Kırık (broken) link URL'lerini döndür — aktif linkler arasından sağlık kontrolü başarısız olanlar
  # broken_url_set verilmişse in-memory filtre yapar (batch preload), yoksa fallback DB sorgusu
  def broken_link_urls(post, broken_url_set = nil)
    active_urls = post.post_media
                      .select { |m| m.link? && !m.removed? }
                      .filter_map { |m| m.media_url.presence }
    return [] if active_urls.empty?

    if broken_url_set
      active_urls.select { |url| broken_url_set.include?(url) }
    else
      LinkHealthCheck.where(url: active_urls, healthy: false).pluck(:url)
    end
  end

  def serialize_comment_mini(comment)
    data = {
      id: comment.id,
      content: comment.content,
      created_at: comment.created_at,
      is_edited: comment.updated_at > comment.created_at + 1.second,
      user: serialize_user_mini(comment.user)
    }
    data[:is_owner] = (current_user&.id == comment.user_id) if current_user
    data
  end
end
