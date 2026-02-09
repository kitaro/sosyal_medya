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
                    .order('(likes_count * 2 + comments_count * 3 + reposts_count * 4) DESC')
                    .page(params[:page])
                    .per(20)

        render json: {
          posts: @posts.map { |p| post_json(p) },
          meta: pagination_meta(@posts)
        }
      end

      # GET /api/v1/trending/users
      def users
        # Users with most followers gained in last 30 days
        # This is a simplified version - you'd want to track follower changes over time
        @users = User.joins(:user_stat)
                    .includes(:user_profile, :user_stat)
                    .order('user_stats.followers_count DESC')
                    .page(params[:page])
                    .per(20)

        render json: {
          users: @users.map { |u| user_json(u) },
          meta: pagination_meta(@users)
        }
      end

      # GET /api/v1/trending/categories
      def categories
        # Categories with most posts in last 7 days
        @categories = Category.joins(:posts)
                             .where('posts.created_at > ?', 7.days.ago)
                             .group('categories.id')
                             .order('COUNT(posts.id) DESC')
                             .page(params[:page])
                             .per(10)

        render json: {
          categories: @categories.map { |c| category_json(c) },
          meta: pagination_meta(@categories)
        }
      end

      private

      def post_json(post)
        {
          id: post.id,
          content: post.content,
          likes_count: post.likes_count,
          comments_count: post.comments_count,
          reposts_count: post.reposts_count,
          engagement_score: (post.likes_count * 2 + post.comments_count * 3 + post.reposts_count * 4),
          created_at: post.created_at,
          user: {
            id: post.user.id,
            username: post.user.username,
            avatar_url: post.user.profile.avatar_url
          }
        }
      end

      def user_json(user)
        {
          id: user.id,
          username: user.username,
          full_name: user.profile.full_name,
          avatar_url: user.profile.avatar_url,
          followers_count: user.stat.followers_count,
          posts_count: user.stat.posts_count
        }
      end

      def category_json(category)
        {
          id: category.id,
          name: category.name,
          slug: category.slug,
          color: category.color,
          posts_count: category.posts_count
        }
      end
    end
  end
end
