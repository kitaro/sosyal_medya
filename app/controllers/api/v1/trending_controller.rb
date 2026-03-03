module Api
  module V1
    class TrendingController < ApplicationController
      skip_before_action :authenticate_user!

      # GET /api/v1/trending/posts
      def posts
        cache_key = "trending:posts:page:#{params[:page] || 1}"

        data = Rails.cache.fetch(cache_key, expires_in: 5.minutes) do
          posts = Post.visible_to_public
                      .where('created_at > ?', 7.days.ago)
                      .includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile)
                      .order(Arel.sql('(likes_count + comments_count * 2 + reposts_count * 3) DESC'))
                      .page(params[:page])
                      .per(20)

          {
            posts: posts.map { |p|
              serialize_post(p, include_reposts_count: true).merge(
                engagement_score: p.likes_count * 1 + p.comments_count * 2 + p.reposts_count * 3
              )
            },
            meta: pagination_meta(posts)
          }
        end

        render json: data
      end

      # GET /api/v1/trending/users
      # current_user'a bağlı filtreleme var — cache'lenmez
      def users
        @users = User.where(account_status: 'active')
                    .joins(:user_stat)
                    .includes(:user_profile, :user_stat, :user_preference)
                    .order('user_stats.followers_count DESC')
                    .page(params[:page])
                    .per([[(params[:per] || 20).to_i, 1].max, 50].min)

        if current_user
          followed_ids = Rails.cache.fetch("user:#{current_user.id}:following_ids", expires_in: 2.minutes) do
            current_user.followships_as_follower.where(status: 'accepted').pluck(:followed_id)
          end
          blocked_ids = current_user.blocked_user_ids
          @users = @users.where.not(id: [current_user.id] + followed_ids + blocked_ids)
        end

        render json: {
          users: @users.map { |u| serialize_user_card(u).merge(posts_count: u.stat.posts_count) },
          meta: pagination_meta(@users)
        }
      end

      # GET /api/v1/trending/hashtags
      def hashtags
        data = Rails.cache.fetch("trending:hashtags", expires_in: 5.minutes) do
          tags = Hashtag.trending(limit: 10)
          {
            hashtags: tags.map { |h|
              serialize_hashtag(h).merge(recent_count: h.recent_count.to_i)
            }
          }
        end

        render json: data
      end

      # GET /api/v1/trending/categories
      def categories
        data = Rails.cache.fetch("trending:categories", expires_in: 5.minutes) do
          engagement_sql = 'SUM(posts.likes_count + posts.comments_count * 2 + posts.reposts_count * 3)'
          cols = "categories.*, #{engagement_sql} AS total_engagement, COUNT(posts.id) AS recent_posts_count"

          # System categories: last 7 days
          system = Category.joins(:posts)
                           .where(user_id: nil)
                           .where('posts.created_at > ?', 7.days.ago)
                           .group('categories.id')
                           .select(cols)
                           .order(Arel.sql("#{engagement_sql} DESC"))
                           .limit(5)

          # User categories: joined via post_categories table (last 10 days)
          user_created = Category.joins(post_categories: :post)
                                 .where.not(user_id: nil)
                                 .where(is_public: true)
                                 .where('posts.created_at > ?', 10.days.ago)
                                 .group('categories.id')
                                 .select(cols)
                                 .order(Arel.sql("#{engagement_sql} DESC"))
                                 .limit(5)

          serialize = ->(c) {
            serialize_category(c).merge(
              total_engagement: c.total_engagement.to_i,
              recent_posts_count: c.recent_posts_count.to_i
            )
          }

          {
            system_categories: system.map(&serialize),
            user_categories: user_created.map(&serialize)
          }
        end

        render json: data
      end
    end
  end
end
