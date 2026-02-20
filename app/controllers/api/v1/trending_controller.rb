module Api
  module V1
    class TrendingController < ApplicationController
      skip_before_action :authenticate_user!

      # GET /api/v1/trending/posts
      def posts
        # Posts from last 7 days, sorted by engagement
        @posts = Post.visible_to_public
                    .where('created_at > ?', 7.days.ago)
                    .includes(:primary_category, :post_images, user: :user_profile)
                    .order(Arel.sql('(likes_count + comments_count * 2 + reposts_count * 3) DESC'))
                    .page(params[:page])
                    .per(20)

        render json: {
          posts: @posts.map { |p|
            serialize_post(p, include_reposts_count: true).merge(
              engagement_score: p.likes_count * 1 + p.comments_count * 2 + p.reposts_count * 3
            )
          },
          meta: pagination_meta(@posts)
        }
      end

      # GET /api/v1/trending/users
      def users
        @users = User.joins(:user_stat)
                    .includes(:user_profile, :user_stat)
                    .order('user_stats.followers_count DESC')
                    .page(params[:page])
                    .per(params[:per] || 20)

        if current_user
          # Exclude current user and already-followed users
          followed_ids = current_user.followships_as_follower
                                     .where(status: 'accepted')
                                     .pluck(:followed_id)
          @users = @users.where.not(id: [current_user.id] + followed_ids)
        end

        render json: {
          users: @users.map { |u| serialize_user_card(u).merge(posts_count: u.stat.posts_count) },
          meta: pagination_meta(@users)
        }
      end

      # GET /api/v1/trending/categories
      def categories
        # Categories with most posts in last 7 days
        @categories = Category.joins(:posts)
                             .where('posts.created_at > ?', 7.days.ago)
                             .group('categories.id')
                             .order(Arel.sql('COUNT(posts.id) DESC'))
                             .page(params[:page])
                             .per(10)

        render json: {
          categories: @categories.map { |c| serialize_category(c) },
          meta: pagination_meta(@categories)
        }
      end
    end
  end
end
