module Api
  module V1
    class PostsController < ApplicationController
      skip_before_action :authenticate_user!, only: [ :index, :show ]

      # GET /api/v1/posts (Feed)
      def index
        per_page = params[:per_page] || 20
        page = params[:page] || 1

        @posts = if current_user
                   following_ids = Followship.where(follower_id: current_user.id, status: 'accepted').select(:followed_id)
                   following_ids_array = Followship.where(follower_id: current_user.id, status: 'accepted').pluck(:followed_id)

                   # Benim ve takip ettiklerimin repost ettiği post ID'leri
                   repost_user_ids = [current_user.id] + following_ids_array
                   reposted_post_ids = Repost.where(user_id: repost_user_ids).select(:original_post_id)
                   repost_user_ids_sql = repost_user_ids.map(&:to_i).join(',')

                   # feed_time: repost varsa repost zamanı, yoksa post zamanı
                   Post.includes(:primary_category, :post_images, :post_media, user: :user_profile)
                       .select("posts.*, GREATEST(posts.created_at, COALESCE(
                         (SELECT MAX(reposts.created_at) FROM reposts
                          WHERE reposts.original_post_id = posts.id
                          AND reposts.user_id IN (#{repost_user_ids_sql})),
                         posts.created_at
                       )) AS feed_time")
                       .where(
                         "visibility = 'public' OR
                          (visibility = 'followers' AND posts.user_id IN (?)) OR
                          posts.user_id = ? OR
                          posts.id IN (?)",
                         following_ids,
                         current_user.id,
                         reposted_post_ids
                       )
                       .order("feed_time DESC")
                       .page(page)
                       .per(per_page)
                 else
                   Post.visible_to_public
                       .includes(:primary_category, :post_images, :post_media, user: :user_profile)
                       .recent
                       .page(page)
                       .per(per_page)
                 end

        # Batch preload: N+1 onleme
        post_ids = @posts.map(&:id)
        liked_post_ids = current_user ? Like.where(user_id: current_user.id, post_id: post_ids).pluck(:post_id).to_set : Set.new
        following_user_ids = current_user ? Followship.where(follower_id: current_user.id, status: 'accepted').pluck(:followed_id).to_set : Set.new
        reposted_map = current_user ? Repost.where(user_id: current_user.id, original_post_id: post_ids).pluck(:original_post_id, :id).to_h : {}

        # Repost bilgisi: hangi post kim tarafından repost edildi
        repost_by_map = {}
        if current_user
          repost_user_ids = [current_user.id] + following_user_ids.to_a
          Repost.where(user_id: repost_user_ids, original_post_id: post_ids)
                .joins(:user)
                .select('reposts.original_post_id, reposts.comment, reposts.user_id, users.username, reposts.created_at')
                .order(created_at: :desc)
                .each do |r|
                  repost_by_map[r.original_post_id] ||= { user_id: r.user_id, username: r.username, comment: r.comment, created_at: r.created_at }
                end
        end

        render json: {
          posts: @posts.map do |post|
            data = {
              id: post.id,
              content: post.content,
              likes_count: post.likes_count,
              comments_count: post.comments_count,
              reposts_count: post.reposts_count,
              created_at: post.created_at,
              user: {
                id: post.user.id,
                username: post.user.username,
                avatar_url: post.user.user_profile&.avatar_url,
                is_following: following_user_ids.include?(post.user_id)
              },
              visibility: post.visibility,
              liked_by_current_user: liked_post_ids.include?(post.id),
              reposted_by_current_user: reposted_map.key?(post.id),
              current_user_repost_id: reposted_map[post.id],
              images: post.post_images.map { |img| { url: img.image_url } },
              primary_category: post.primary_category ? { id: post.primary_category.id, name: post.primary_category.name, color: post.primary_category.color } : nil
            }
            if (repost_info = repost_by_map[post.id])
              data[:reposted_by] = repost_info[:username]
              data[:reposted_by_id] = repost_info[:user_id]
              data[:reposted_at] = repost_info[:created_at]
              data[:repost_comment] = repost_info[:comment] if repost_info[:comment].present?
            end
            data
          end,
          meta: pagination_meta(@posts).merge(per_page: @posts.limit_value)
        }
      end

      # GET /api/v1/posts/:id
      def show
        @post = Post.includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile).find(params[:id])

        unless @post.visible_to?(current_user)
          render json: { error: "Post not accessible" }, status: :forbidden
          return
        end

        render json: {
          post: serialize_post(@post,
            include_visibility: true,
            include_reposts_count: true,
            include_category: true,
            include_media: true,
            detailed_media: true,
            include_all_categories: true,
            include_current_user_state: true
          )
        }
      end

      # POST /api/v1/posts
      def create
        @post = current_user.posts.build(post_params)

        if @post.save
          # Handle images (max 4)
          if params[:images].present?
            Array(params[:images]).first(4).each_with_index do |image, index|
              @post.post_images.create!(image_url: image[:url], position: image[:position] || index)
            end
          end

          # Handle additional categories
          if params[:category_ids].present?
            params[:category_ids].each do |category_id|
              @post.post_categories.create!(category_id: category_id)
            end
          end

          render json: {
            post: serialize_post(@post,
              include_visibility: true,
              include_reposts_count: true,
              include_category: true,
              include_media: true,
              detailed_media: true,
              include_current_user_state: true
            )
          }, status: :created
        else
          render json: { errors: @post.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/posts/:id
      def update
        @post = Post.find(params[:id])
        authorize @post

        if @post.update(post_params)
          render json: {
            post: serialize_post(@post,
              include_visibility: true,
              include_reposts_count: true,
              include_category: true,
              include_media: true,
              detailed_media: true,
              include_current_user_state: true
            )
          }
        else
          render json: { errors: @post.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/posts/:id
      def destroy
        @post = Post.find(params[:id])
        authorize @post

        @post.destroy
        render json: { message: "Post deleted successfully" }
      end

      private

      def post_params
        params.require(:post).permit(:content, :primary_category_id, :visibility)
      end
    end
  end
end
