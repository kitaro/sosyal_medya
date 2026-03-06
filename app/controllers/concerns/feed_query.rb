module FeedQuery
  extend ActiveSupport::Concern

  private

  VISIBILITY_CONDITIONS = {
    all: "1=1",
    public: "posts.visibility = 'public'",
    public_and_followers: "posts.visibility IN ('public', 'followers')",
    followers: "posts.visibility = 'followers'",
    private: "posts.visibility = 'private'"
  }.freeze

  def build_regular_posts_sql(user_id:, visibility: :all)
    condition = VISIBILITY_CONDITIONS.fetch(visibility, VISIBILITY_CONDITIONS[:all])
    sanitize_feed_sql(<<~SQL, user_id.to_i)
      SELECT posts.id AS post_id, posts.created_at AS feed_time,
             NULL::integer AS repost_user_id, NULL::varchar AS repost_username,
             NULL::text AS repost_comment, NULL::integer AS repost_id
      FROM posts
      INNER JOIN users ON users.id = posts.user_id AND users.account_status = 'active'
      WHERE posts.deleted_at IS NULL AND posts.user_id = ? AND #{condition}
    SQL
  end

  def build_feed_regular_sql(current_user_id:, following_ids:, blocked_user_ids: [])
    blocked_filter = if blocked_user_ids.any?
      sanitize_feed_sql("AND posts.user_id NOT IN (?)", blocked_user_ids)
    else
      ""
    end

    sanitize_feed_sql(<<~SQL, current_user_id.to_i, following_ids)
      SELECT posts.id AS post_id, posts.created_at AS feed_time,
             NULL::integer AS repost_user_id, NULL::varchar AS repost_username,
             NULL::text AS repost_comment, NULL::integer AS repost_id
      FROM posts
      INNER JOIN users ON users.id = posts.user_id AND users.account_status = 'active'
      WHERE posts.deleted_at IS NULL
        AND (posts.user_id = ?
             OR posts.visibility = 'public'
             OR (posts.visibility = 'followers' AND posts.user_id IN (?)))
        #{blocked_filter}
    SQL
  end

  def build_repost_sql(user_ids:, blocked_user_ids: [])
    blocked_filter = if blocked_user_ids.any?
      sanitize_feed_sql("AND reposts.user_id NOT IN (?) AND posts.user_id NOT IN (?)", blocked_user_ids, blocked_user_ids)
    else
      ""
    end

    sanitize_feed_sql(<<~SQL, user_ids)
      SELECT reposts.original_post_id AS post_id, reposts.created_at AS feed_time,
             reposts.user_id AS repost_user_id, users.username AS repost_username,
             reposts.comment AS repost_comment, reposts.id AS repost_id
      FROM reposts
      INNER JOIN users ON users.id = reposts.user_id AND users.account_status = 'active'
      INNER JOIN posts ON posts.id = reposts.original_post_id AND posts.deleted_at IS NULL
      INNER JOIN users AS post_authors ON post_authors.id = posts.user_id AND post_authors.account_status = 'active'
      WHERE reposts.user_id IN (?)
        #{blocked_filter}
    SQL
  end

  ALLOWED_FEED_ORDERS = %w[feed_time\ DESC bookmarks_received_count\ DESC].freeze

  def execute_feed_query(source_sql, page:, per_page:, order: 'feed_time DESC')
    safe_order = ALLOWED_FEED_ORDERS.include?(order) ? order : ALLOWED_FEED_ORDERS.first
    limit = (per_page + 1).to_i.clamp(1, 51)
    offset = ((page - 1) * per_page).to_i.clamp(0, 100_000)

    # Bir fazla satır çek — has_next_page tespiti için (COUNT sorgusu eliminasyonu)
    feed_rows = ActiveRecord::Base.connection.select_all(
      sanitize_feed_sql("#{source_sql} ORDER BY #{safe_order} LIMIT ? OFFSET ?", limit, offset)
    ).to_a

    has_next_page = feed_rows.size > per_page
    feed_rows = feed_rows.first(per_page) if has_next_page
    [feed_rows, has_next_page]
  end

  def sanitize_feed_params
    per_page = [[(params[:per_page] || 20).to_i, 1].max, 50].min
    page = [(params[:page] || 1).to_i, 1].max
    [page, per_page]
  end

  def sanitize_feed_sql(template, *binds)
    ActiveRecord::Base.sanitize_sql_array([template, *binds])
  end
end
