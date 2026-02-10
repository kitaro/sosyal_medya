module Api
  module V1
    class SearchController < ApplicationController
      skip_before_action :authenticate_user!, only: [:index, :users, :posts, :categories]

      # GET /api/v1/search?q=query
      def index
        query = params[:q].to_s.strip.first(100)

        if query.blank?
          render json: { error: 'Query parameter is required' }, status: :bad_request
          return
        end

        @users = User.where('username ILIKE ? OR email ILIKE ?', "%#{query}%", "%#{query}%")
                    .includes(:user_profile, :user_stat)
                    .limit(5)

        @posts = Post.visible_to_public
                    .where('content ILIKE ?', "%#{query}%")
                    .includes(:primary_category, user: :user_profile)
                    .recent
                    .limit(10)

        @categories = Category.where('name ILIKE ?', "%#{query}%")
                             .limit(5)

        render json: {
          users: @users.map { |u| serialize_user_card(u) },
          posts: @posts.map { |p| post_json(p) },
          categories: @categories.map { |c| serialize_category(c) }
        }
      end

      # GET /api/v1/search/users?q=query
      def users
        query = params[:q].to_s.strip.first(100)

        @users = User.where('username ILIKE ? OR email ILIKE ?', "%#{query}%", "%#{query}%")
                    .includes(:user_profile, :user_stat)
                    .page(params[:page])
                    .per(20)

        render json: {
          users: @users.map { |u| serialize_user_card(u) },
          meta: pagination_meta(@users)
        }
      end

      # GET /api/v1/search/posts?q=query
      def posts
        query = params[:q].to_s.strip.first(100)

        @posts = Post.visible_to_public
                    .where('content ILIKE ?', "%#{query}%")
                    .includes(:primary_category, :post_images, user: :user_profile)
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
        query = params[:q].to_s.strip.first(100)

        @categories = Category.where('name ILIKE ? OR description ILIKE ?', "%#{query}%", "%#{query}%")
                             .page(params[:page])
                             .per(20)

        render json: {
          categories: @categories.map { |c| serialize_category(c) },
          meta: pagination_meta(@categories)
        }
      end

      private

      # SearchController uses "category:" key (not "primary_category:")
      # so post_json stays local to preserve frontend API contract
      def post_json(post)
        data = {
          id: post.id,
          content: post.content,
          likes_count: post.likes_count,
          comments_count: post.comments_count,
          created_at: post.created_at,
          user: serialize_user_mini(post.user)
        }
        if post.primary_category
          data[:category] = { name: post.primary_category.name, color: post.primary_category.color }
        end
        data
      end
    end
  end
end
