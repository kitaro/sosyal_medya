module Api
  module V1
    class CategoriesController < ApplicationController
      skip_before_action :authenticate_user!, only: [:index, :show, :system, :posts]

      # GET /api/v1/categories
      def index
        @categories = Category.includes(:user)
                             .order(posts_count: :desc)
                             .page(params[:page])
                             .per(50)

        render json: {
          categories: @categories.map { |c| category_json(c) },
          meta: pagination_meta(@categories)
        }
      end

      # GET /api/v1/categories/system
      def system
        @categories = Category.system.order(:name)

        render json: {
          categories: @categories.map { |c| category_json(c) }
        }
      end

      # GET /api/v1/categories/user_created
      def user_created
        @categories = if current_user
                       Category.user_created
                              .where('user_id = ? OR is_public = ?', current_user.id, true)
                              .order(posts_count: :desc)
                     else
                       Category.user_created.public_categories.order(posts_count: :desc)
                     end

        render json: {
          categories: @categories.map { |c| category_json(c) }
        }
      end

      # GET /api/v1/categories/:id
      def show
        @category = Category.find(params[:id])

        render json: { category: category_json(@category, detailed: true) }
      end

      # POST /api/v1/categories
      def create
        @category = current_user.categories.build(category_params)

        if @category.save
          render json: {
            message: 'Category created successfully',
            category: category_json(@category)
          }, status: :created
        else
          render json: { errors: @category.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/categories/:id
      def update
        @category = Category.find(params[:id])

        # Only owner can update user categories
        if @category.user_category? && @category.user != current_user
          render json: { error: 'Unauthorized' }, status: :unauthorized
          return
        end

        if @category.update(category_params)
          render json: {
            message: 'Category updated successfully',
            category: category_json(@category)
          }
        else
          render json: { errors: @category.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/categories/:id
      def destroy
        @category = Category.find(params[:id])

        # Cannot delete system categories
        if @category.system_category?
          render json: { error: 'Cannot delete system categories' }, status: :forbidden
          return
        end

        # Only owner can delete
        if @category.user != current_user
          render json: { error: 'Unauthorized' }, status: :unauthorized
          return
        end

        @category.destroy
        render json: { message: 'Category deleted successfully' }
      end

      # GET /api/v1/categories/:id/posts
      def posts
        @category = Category.find(params[:id])
        @posts = @category.posts
                         .includes(:user, :post_images, :post_media)
                         .visible_to_public
                         .recent
                         .page(params[:page])
                         .per(20)

        render json: {
          posts: @posts.map { |p| post_json(p) },
          meta: pagination_meta(@posts)
        }
      end

      private

      def category_params
        params.require(:category).permit(:name, :description, :icon, :color, :is_public)
      end

      def category_json(category, detailed: false)
        data = {
          id: category.id,
          name: category.name,
          slug: category.slug,
          color: category.color,
          icon: category.icon,
          posts_count: category.posts_count,
          system_category: category.system_category?
        }

        if detailed
          data[:description] = category.description
          data[:is_public] = category.is_public if category.user_category?
          data[:creator] = {
            id: category.user&.id,
            username: category.user&.username
          } if category.user_category?
        end

        data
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
          }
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
