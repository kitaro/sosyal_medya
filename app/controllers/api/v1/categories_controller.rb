module Api
  module V1
    class CategoriesController < ApplicationController
      include PrivacyCheckable
      skip_before_action :authenticate_user!, only: [:index, :show, :system, :posts]

      # GET /api/v1/categories
      def index
        @categories = Category.includes(:user)
                             .order(posts_count: :desc)
                             .page(params[:page])
                             .per(50)

        render json: {
          categories: @categories.map { |c| serialize_category(c) },
          meta: pagination_meta(@categories)
        }
      end

      # GET /api/v1/categories/system
      def system
        @categories = Category.system.order(:name)

        render json: {
          categories: @categories.map { |c| serialize_category(c) }
        }
      end

      # GET /api/v1/categories/my — current user'ın post atabileceği kategoriler
      def my
        render json: {
          system_categories: Category.system.order(:name).map { |c| serialize_category(c) },
          user_categories: current_user.categories.order(posts_count: :desc).map { |c| serialize_category(c) }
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
          categories: @categories.map { |c| serialize_category(c) }
        }
      end

      # GET /api/v1/categories/:id
      def show
        @category = Category.includes(:user).find_by_slug_or_id!(params[:id])

        return if private_category_restricted?(@category)

        render json: { category: serialize_category(@category, detailed: true) }
      end

      # POST /api/v1/categories
      def create
        @category = current_user.categories.build(category_params)

        if @category.save
          render json: {
            message: 'Category created successfully',
            category: serialize_category(@category)
          }, status: :created
        else
          render json: { errors: @category.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/categories/:id
      def update
        @category = Category.find(params[:id])
        authorize @category

        if @category.update(category_params)
          render json: {
            message: 'Category updated successfully',
            category: serialize_category(@category)
          }
        else
          render json: { errors: @category.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/categories/:id
      def destroy
        @category = Category.find(params[:id])
        authorize @category

        @category.destroy
        render json: { message: 'Category deleted successfully' }
      end

      # GET /api/v1/categories/:id/posts
      def posts
        @category = Category.find_by_slug_or_id!(params[:id])

        return if private_category_restricted?(@category)

        base = if @category.system_category?
                 @category.posts
               else
                 Post.where(primary_category_id: @category.id)
                     .or(Post.where(id: PostCategory.where(category_id: @category.id).select(:post_id)))
               end
        @posts = base.includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile)
                     .recent

        if params[:user_id].present?
          target_user = User.find_by_username_or_id!(params[:user_id])
          @posts = @posts.where(user_id: target_user.id)
                         .visible_posts_of(target_user, current_user)
        else
          @posts = current_user ? @posts.visible_to_user(current_user) : @posts.visible_to_public
        end
        @posts = @posts.page(params[:page]).per(20)

        liked_ids, bookmarked_ids, reposted_ids = preload_current_user_state(@posts, current_user)
        comments_map = preload_preview_comments(@posts.map(&:id))
        broken_urls = preload_broken_urls(@posts)

        render json: {
          posts: @posts.map { |p|
            serialize_post(p,
              include_visibility: true,
              include_reposts_count: true,
              include_category: true,
              include_media: true,
              liked_post_ids: liked_ids,
              bookmarked_post_ids: bookmarked_ids,
              reposted_post_ids: reposted_ids,
              preview_comments_map: comments_map,
              broken_url_set: broken_urls
            )
          },
          meta: pagination_meta(@posts)
        }
      end

      private

      def category_params
        params.require(:category).permit(:name, :description, :icon, :color, :is_public)
      end
    end
  end
end
