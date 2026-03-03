module Api
  module V1
    module Admin
      class DashboardController < BaseController
        # GET /api/v1/admin/dashboard
        def index
          render json: {
            overview: dashboard_overview,
            recent_users: recent_users,
            recent_posts: recent_posts,
            pending_reports: pending_reports_count
          }
        end

        # GET /api/v1/admin/stats
        def stats
          render json: {
            users: user_stats,
            posts: post_stats,
            engagement: engagement_stats,
            growth: growth_stats
          }
        end

        private

        def dashboard_overview
          Rails.cache.fetch("admin:dashboard:overview", expires_in: 5.minutes) do
            counts = ActiveRecord::Base.connection.select_one(<<~SQL)
              SELECT
                (SELECT COUNT(*) FROM users) AS total_users,
                (SELECT COUNT(*) FROM users WHERE account_status = 'active') AS active_users,
                (SELECT COUNT(*) FROM users WHERE email_verified = true) AS verified_users,
                (SELECT COUNT(*) FROM posts) AS total_posts,
                (SELECT COUNT(*) FROM comments) AS total_comments,
                (SELECT COUNT(*) FROM likes) AS total_likes,
                (SELECT COUNT(*) FROM categories WHERE user_id IS NULL) AS total_categories
            SQL
            counts.symbolize_keys
          end
        end

        def recent_users
          User.includes(:user_profile, :user_stat)
              .order(created_at: :desc)
              .limit(5)
              .map { |u| user_summary(u) }
        end

        def recent_posts
          Post.includes(:user, :primary_category)
              .order(created_at: :desc)
              .limit(5)
              .map { |p| post_summary(p) }
        end

        def pending_reports_count
          Report.pending.count
        end

        def user_stats
          Rails.cache.fetch("admin:stats:users", expires_in: 5.minutes) do
            ActiveRecord::Base.connection.select_one(<<~SQL).symbolize_keys
              SELECT
                COUNT(*) AS total,
                COUNT(*) FILTER (WHERE account_status = 'active') AS active,
                COUNT(*) FILTER (WHERE account_status = 'suspended') AS suspended,
                COUNT(*) FILTER (WHERE account_status = 'deleted') AS deleted,
                COUNT(*) FILTER (WHERE email_verified = true) AS verified,
                COUNT(*) FILTER (WHERE email_verified = false) AS unverified
              FROM users
            SQL
          end
        end

        def post_stats
          Rails.cache.fetch("admin:stats:posts", expires_in: 5.minutes) do
            ActiveRecord::Base.connection.select_one(<<~SQL).symbolize_keys
              SELECT
                COUNT(*) AS total,
                COUNT(*) FILTER (WHERE visibility = 'public') AS public,
                COUNT(*) FILTER (WHERE visibility = 'followers') AS followers_only,
                COUNT(*) FILTER (WHERE visibility = 'private') AS private,
                COUNT(DISTINCT pi.post_id) AS with_images,
                COUNT(DISTINCT pm.post_id) AS with_media
              FROM posts
              LEFT JOIN post_images pi ON pi.post_id = posts.id
              LEFT JOIN post_media pm ON pm.post_id = posts.id
            SQL
          end
        end

        def engagement_stats
          Rails.cache.fetch("admin:stats:engagement", expires_in: 5.minutes) do
            row = ActiveRecord::Base.connection.select_one(<<~SQL)
              SELECT
                (SELECT COUNT(*) FROM posts) AS total_posts,
                (SELECT COUNT(*) FROM likes) AS total_likes,
                (SELECT COUNT(*) FROM comments) AS total_comments,
                (SELECT COUNT(*) FROM reposts) AS total_reposts,
                (SELECT COUNT(*) FROM bookmarks) AS total_bookmarks
            SQL
            total_posts = row['total_posts'].to_i
            likes = row['total_likes'].to_i
            comments = row['total_comments'].to_i
            {
              total_likes: likes,
              total_comments: comments,
              total_reposts: row['total_reposts'].to_i,
              total_bookmarks: row['total_bookmarks'].to_i,
              avg_likes_per_post: total_posts > 0 ? (likes.to_f / total_posts).round(2) : 0,
              avg_comments_per_post: total_posts > 0 ? (comments.to_f / total_posts).round(2) : 0
            }
          end
        end

        def growth_stats
          Rails.cache.fetch("admin:stats:growth", expires_in: 5.minutes) do
            now = Time.current
            ActiveRecord::Base.connection.select_one(
              ActiveRecord::Base.sanitize_sql_array([<<~SQL, now - 7.days, now - 30.days, now - 7.days, now - 30.days])
                SELECT
                  (SELECT COUNT(*) FROM users WHERE created_at > ?) AS users_last_7_days,
                  (SELECT COUNT(*) FROM users WHERE created_at > ?) AS users_last_30_days,
                  (SELECT COUNT(*) FROM posts WHERE created_at > ?) AS posts_last_7_days,
                  (SELECT COUNT(*) FROM posts WHERE created_at > ?) AS posts_last_30_days
              SQL
            ).symbolize_keys
          end
        end

        def user_summary(user)
          {
            id: user.id,
            username: user.username,
            email: user.email,
            account_status: user.account_status,
            email_verified: user.email_verified,
            created_at: user.created_at,
            stats: {
              followers_count: user.stat.followers_count,
              following_count: user.stat.following_count,
              posts_count: user.stat.posts_count,
              sign_in_count: user.stat.sign_in_count,
              likes_received_count: user.stat.likes_received_count,
              comments_received_count: user.stat.comments_received_count,
              reposts_received_count: user.stat.reposts_received_count
            }
          }
        end

        def post_summary(post)
          {
            id: post.id,
            short_code: post.short_code,
            content: post.content.truncate(100),
            visibility: post.visibility,
            likes_count: post.likes_count,
            comments_count: post.comments_count,
            reposts_count: post.reposts_count,
            views_count: post.views_count,
            user_id: post.user_id,
            username: post.user.username,
            category: post.primary_category&.name,
            created_at: post.created_at
          }
        end
      end
    end
  end
end
