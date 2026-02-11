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
          user_status_counts = User.group(:account_status).count
          total_users = user_status_counts.values.sum
          {
            total_users: total_users,
            active_users: user_status_counts['active'] || 0,
            verified_users: User.verified.count,
            total_posts: Post.count,
            total_comments: Comment.count,
            total_likes: Like.count,
            total_categories: Category.system.count
          }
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
          # Implement when reports table is added
          0
        end

        def user_stats
          status_counts = User.group(:account_status).count
          verified_counts = User.group(:email_verified).count
          total = status_counts.values.sum
          {
            total: total,
            active: status_counts['active'] || 0,
            suspended: status_counts['suspended'] || 0,
            deleted: status_counts['deleted'] || 0,
            verified: verified_counts[true] || 0,
            unverified: verified_counts[false] || 0
          }
        end

        def post_stats
          visibility_counts = Post.group(:visibility).count
          total = visibility_counts.values.sum
          {
            total: total,
            public: visibility_counts['public'] || 0,
            followers_only: visibility_counts['followers'] || 0,
            private: visibility_counts['private'] || 0,
            with_images: Post.joins(:post_images).distinct.count,
            with_media: Post.joins(:post_media).distinct.count
          }
        end

        def engagement_stats
          total_posts = Post.count
          likes_count = Like.count
          comments_count = Comment.count
          {
            total_likes: likes_count,
            total_comments: comments_count,
            total_reposts: Repost.count,
            total_bookmarks: Bookmark.count,
            avg_likes_per_post: total_posts > 0 ? (likes_count.to_f / total_posts).round(2) : 0,
            avg_comments_per_post: total_posts > 0 ? (comments_count.to_f / total_posts).round(2) : 0
          }
        end

        def growth_stats
          {
            users_last_7_days: User.where('created_at > ?', 7.days.ago).count,
            users_last_30_days: User.where('created_at > ?', 30.days.ago).count,
            posts_last_7_days: Post.where('created_at > ?', 7.days.ago).count,
            posts_last_30_days: Post.where('created_at > ?', 30.days.ago).count
          }
        end

        def user_summary(user)
          {
            id: user.id,
            username: user.username,
            email: user.email,
            account_status: user.account_status,
            email_verified: user.email_verified,
            followers_count: user.stat.followers_count,
            posts_count: user.stat.posts_count,
            created_at: user.created_at
          }
        end

        def post_summary(post)
          {
            id: post.id,
            content: post.content.truncate(100),
            visibility: post.visibility,
            likes_count: post.likes_count,
            comments_count: post.comments_count,
            user: {
              id: post.user.id,
              username: post.user.username
            },
            created_at: post.created_at
          }
        end
      end
    end
  end
end
