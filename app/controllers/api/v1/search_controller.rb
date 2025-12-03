module Api
  module V1
    class SearchController < ApplicationController
      skip_before_action :authenticate_user!, only: [:index, :users, :posts, :categories]

      # GET /api/v1/search?q=query
      def index
        query = params[:q]

        if query.blank?
          render json: { error: 'Query parameter is required' }, status: :bad_request
          return
        end

        @users = User.where('username ILIKE ? OR email ILIKE ?', "%#{query}%", "%#{query}%")
                    .includes(:user_profile)
                    .limit(5)

        @posts = Post.visible_to_public
                    .where('content ILIKE ?', "%#{query}%")
                    .includes(:user, :primary_category)
                    .recent
                    .limit(10)

        @categories = Category.where('name ILIKE ?', "%#{query}%")
                             .limit(5)

        render json: {
          users: @users.map { |u| user_json(u) },
          posts: @posts.map { |p| post_json(p) },
          categories: @categories.map { |c| category_json(c) }
        }
      end

      # GET /api/v1/search/users?q=query
      def users
        query = params[:q]

        @users = User.where('username ILIKE ? OR email ILIKE ?', "%#{query}%", "%#{query}%")
                    .includes(:user_profile, :user_stat)
                    .page(params[:page])
                    .per(20)

        render json: {
          users: @users.map { |u| user_json(u) },
          meta: pagination_meta(@users)
        }
      end

      # GET /api/v1/search/posts?q=query
      def posts
        query = params[:q]

        @posts = Post.visible_to_public
                    .where('content ILIKE ?', "%#{query}%")
                    .includes(:user, :primary_category, :post_images)
                    .recent
                    .page(params[:page])
                    .per(20)

        render json: {
          posts: @posts.map { |p| post_json(p) },
          meta: pagination_meta(@posts)
        }
      end

      # GET /api/v1/search/categories?q=query
      def categories
        query = params[:q]

        @categories = Category.where('name ILIKE ? OR description ILIKE ?', "%#{query}%", "%#{query}%")
                             .page(params[:page])
                             .per(20)

        render json: {
          categories: @categories.map { |c| category_json(c) },
          meta: pagination_meta(@categories)
        }
      end

      private

      def user_json(user)
        {
          id: user.id,
          username: user.username,
          full_name: user.profile.full_name,
          avatar_url: user.profile.avatar_url,
          bio: user.profile.bio,
          followers_count: user.stat.followers_count
        }
      end

      def post_json(post)
        {
          id: post.id,
          content: post.content,
          likes_count: post.likes_count,
          comments_count: post.comments_count,
          created_at: post.created_at,
          user: {
            id: post.user.id,
            username: post.user.username,
            avatar_url: post.user.profile.avatar_url
          },
          category: {
            name: post.primary_category.name,
            color: post.primary_category.color
          }
        }
      end

      def category_json(category)
        {
          id: category.id,
          name: category.name,
          slug: category.slug,
          posts_count: category.posts_count,
          color: category.color
        }
      end

      def pagination_meta(collection)
        {
          current_page: collection.current_page,
          total_pages: collection.total_pages,
          total_count: collection.total_count
        }
      end
    end
  end
end
