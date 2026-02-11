module FeedQuery
  extend ActiveSupport::Concern

  private

  def build_regular_posts_sql(user_id:, visibility_condition: "1=1")
    <<~SQL
      SELECT posts.id AS post_id, posts.created_at AS feed_time,
             NULL::integer AS repost_user_id, NULL::varchar AS repost_username,
             NULL::text AS repost_comment
      FROM posts
      WHERE posts.user_id = #{user_id.to_i} AND #{visibility_condition}
    SQL
  end

  def build_feed_regular_sql(current_user_id:, following_ids_sql:)
    <<~SQL
      SELECT posts.id AS post_id, posts.created_at AS feed_time,
             NULL::integer AS repost_user_id, NULL::varchar AS repost_username,
             NULL::text AS repost_comment
      FROM posts
      WHERE (posts.user_id = #{current_user_id.to_i}
             OR posts.visibility = 'public'
             OR (posts.visibility = 'followers' AND posts.user_id IN (#{following_ids_sql})))
    SQL
  end

  def build_repost_sql(user_ids_sql:)
    <<~SQL
      SELECT reposts.original_post_id AS post_id, reposts.created_at AS feed_time,
             reposts.user_id AS repost_user_id, users.username AS repost_username,
             reposts.comment AS repost_comment
      FROM reposts
      INNER JOIN users ON users.id = reposts.user_id
      INNER JOIN posts ON posts.id = reposts.original_post_id
      WHERE reposts.user_id IN (#{user_ids_sql})
    SQL
  end

  def execute_feed_query(source_sql, page:, per_page:, order: 'feed_time DESC')
    total_count = ActiveRecord::Base.connection.select_value("SELECT COUNT(*) FROM (#{source_sql}) AS feed").to_i
    offset = (page - 1) * per_page
    feed_rows = ActiveRecord::Base.connection.select_all(
      "#{source_sql} ORDER BY #{order} LIMIT #{per_page.to_i} OFFSET #{offset.to_i}"
    ).to_a
    [feed_rows, total_count]
  end

  def sanitize_feed_params
    per_page = [[(params[:per_page] || 20).to_i, 1].max, 50].min
    page = [(params[:page] || 1).to_i, 1].max
    [page, per_page]
  end
end
