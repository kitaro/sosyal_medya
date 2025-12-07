module Api
  module V1
    class PostsController < ApplicationController
      skip_before_action :authenticate_user!, only: [ :index, :show ]

      # GET /api/v1/posts (Feed)
      def index
        per_page = params[:per_page] || 20
        page = params[:page] || 1

        @posts = if current_user
                   # Authenticated feed: own posts + following users' posts + public posts
                   Post.includes(:primary_category, :post_images, :post_media, user: :user_profile)
                       .where(
                         "visibility = 'public' OR
                          (visibility = 'followers' AND posts.user_id IN (?)) OR
                          posts.user_id = ?",
                         current_user.following.pluck(:id),
                         current_user.id
                       )
                       .recent
                       .page(page)
                       .per(per_page)
                 else
                   # Public feed
                   Post.visible_to_public
                       .includes(:user, :primary_category, :post_images, :post_media)
                       .recent
                       .page(page)
                       .per(per_page)
                 end

        # Kullanıcının beğendiği postları önceden alıyoruz (N+1 önleme)
        liked_post_ids = current_user&.likes&.pluck(:post_id) || []

        render json: {
          posts: @posts.map do |post|
            {
              id: post.id,
              content: post.content,
              likes_count: post.likes_count,
              comments_count: post.comments_count,
              created_at: post.created_at,
              user: {
                id: post.user.id,
                username: post.user.username,
                avatar_url: post.user.user_profile&.avatar_url,
                is_following: current_user&.following?(post.user) || false
              },
              liked_by_current_user: liked_post_ids.include?(post.id)
            }
          end,
          meta: {
            current_page: @posts.current_page,
            total_pages: @posts.total_pages,
            total_count: @posts.total_count,
            per_page: @posts.limit_value
          }
        }
      end

      # GET /api/v1/posts/:id
      def show
        @post = Post.includes(:user, :primary_category, :categories, :post_images, :post_media).find(params[:id])

        unless @post.visible_to?(current_user)
          render json: { error: "Post not accessible" }, status: :forbidden
          return
        end

        render json: { post: post_json(@post, detailed: true) }
      end

      # POST /api/v1/posts
      def create
        @post = current_user.posts.build(post_params)

        if @post.save
          # Handle images
          if params[:images].present?
            params[:images].each_with_index do |image, index|
              @post.post_images.create!(image_url: image[:url], position: index)
            end
          end

          # Handle additional categories
          if params[:category_ids].present?
            params[:category_ids].each do |category_id|
              @post.post_categories.create!(category_id: category_id)
            end
          end

          render json: { post: post_json(@post) }, status: :created
        else
          render json: { errors: @post.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/posts/:id
      def update
        @post = Post.find(params[:id])
        authorize_post!(@post)

        if @post.update(post_params)
          render json: { post: post_json(@post) }
        else
          render json: { errors: @post.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/posts/:id
      def destroy
        @post = Post.find(params[:id])
        authorize_post!(@post)

        @post.destroy
        render json: { message: "Post deleted successfully" }
      end

      private

      def post_params
        params.require(:post).permit(:content, :primary_category_id, :visibility)
      end

      def authorize_post!(post)
        unless current_user == post.user
          render json: { error: "Unauthorized" }, status: :unauthorized
        end
      end

      def post_json(post, detailed: false)
        data = {
          id: post.id,
          content: post.content,
          visibility: post.visibility,
          likes_count: post.likes_count,
          comments_count: post.comments_count,
          reposts_count: post.reposts_count,
          created_at: post.created_at,
          user: {
            id: post.user.id,
            username: post.user.username,
            avatar_url: post.user.profile.avatar_url
          },
          primary_category: {
            id: post.primary_category.id,
            name: post.primary_category.name,
            color: post.primary_category.color
          },
          images: post.post_images.map { |img| { url: img.image_url, position: img.position } },
          media: post.post_media.map { |m| { type: m.media_type, url: m.media_url, data: m.media_data } }
        }

        if current_user
          data[:liked_by_current_user] = post.liked_by?(current_user)
          data[:bookmarked_by_current_user] = post.bookmarked_by?(current_user)
        end

        if detailed
          data[:categories] = post.categories.map { |c| { id: c.id, name: c.name } }
        end

        data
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
