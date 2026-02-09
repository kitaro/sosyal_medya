module Api
  module V1
    class PostsController < ApplicationController
      skip_before_action :authenticate_user!, only: [ :index, :show ]

      # GET /api/v1/posts (Feed)
      def index
        per_page = (params[:per_page] || 20).to_i
        page = (params[:page] || 1).to_i

        if current_user
          following_ids_array = Followship.where(follower_id: current_user.id, status: 'accepted').pluck(:followed_id)
          repost_user_ids = [current_user.id] + following_ids_array

          following_ids_sql = following_ids_array.empty? ? '0' : following_ids_array.map(&:to_i).join(',')
          repost_user_ids_sql = repost_user_ids.map(&:to_i).join(',')

          # Normal postlar: benim + takip ettiklerimin + public
          regular_sql = <<~SQL
            SELECT posts.id AS post_id, posts.created_at AS feed_time,
                   NULL::integer AS repost_user_id, NULL::varchar AS repost_username,
                   NULL::text AS repost_comment
            FROM posts
            WHERE (posts.user_id = #{current_user.id.to_i}
                   OR posts.visibility = 'public'
                   OR (posts.visibility = 'followers' AND posts.user_id IN (#{following_ids_sql})))
          SQL

          # Her repost ayrı bir feed girdisi olarak gösterilir
          repost_sql = <<~SQL
            SELECT reposts.original_post_id AS post_id, reposts.created_at AS feed_time,
                   reposts.user_id AS repost_user_id, users.username AS repost_username,
                   reposts.comment AS repost_comment
            FROM reposts
            INNER JOIN users ON users.id = reposts.user_id
            INNER JOIN posts ON posts.id = reposts.original_post_id
            WHERE reposts.user_id IN (#{repost_user_ids_sql})
          SQL

          count_sql = "SELECT COUNT(*) FROM ((#{regular_sql}) UNION ALL (#{repost_sql})) AS feed"
          total_count = ActiveRecord::Base.connection.select_value(count_sql).to_i
          total_pages = [ 1, (total_count.to_f / per_page).ceil ].max

          offset = (page - 1) * per_page
          feed_sql = "(#{regular_sql}) UNION ALL (#{repost_sql}) ORDER BY feed_time DESC LIMIT #{per_page} OFFSET #{offset}"
          feed_rows = ActiveRecord::Base.connection.select_all(feed_sql).to_a

          # Post'ları yükle
          post_ids = feed_rows.map { |r| r['post_id'] }.uniq
          posts_map = Post.includes(:primary_category, :post_images, :post_media, user: :user_profile)
                          .where(id: post_ids)
                          .index_by(&:id)

          # Current user state
          liked_post_ids = Like.where(user_id: current_user.id, post_id: post_ids).pluck(:post_id).to_set
          reposted_map = Repost.where(user_id: current_user.id, original_post_id: post_ids).pluck(:original_post_id, :id).to_h
          following_user_ids_set = following_ids_array.to_set

          render json: {
            posts: feed_rows.filter_map do |row|
              post = posts_map[row['post_id']]
              next unless post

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
                  is_following: following_user_ids_set.include?(post.user_id)
                },
                visibility: post.visibility,
                liked_by_current_user: liked_post_ids.include?(post.id),
                reposted_by_current_user: reposted_map.key?(post.id),
                current_user_repost_id: reposted_map[post.id],
                images: post.post_images.map { |img| { url: img.image_url } },
                primary_category: post.primary_category ? { id: post.primary_category.id, name: post.primary_category.name, color: post.primary_category.color } : nil,
                feed_item_key: row['repost_user_id'].present? ? "repost-#{row['repost_user_id']}-#{post.id}" : "post-#{post.id}"
              }

              if row['repost_user_id'].present?
                data[:reposted_by] = row['repost_username']
                data[:reposted_by_id] = row['repost_user_id'].to_i
                data[:reposted_at] = row['feed_time']
                data[:repost_comment] = row['repost_comment'] if row['repost_comment'].present?
              end

              data
            end,
            meta: {
              current_page: page,
              total_pages: total_pages,
              total_count: total_count,
              per_page: per_page
            }
          }
        else
          @posts = Post.visible_to_public
                       .includes(:primary_category, :post_images, :post_media, user: :user_profile)
                       .recent
                       .page(page)
                       .per(per_page)

          render json: {
            posts: @posts.map do |post|
              {
                id: post.id,
                content: post.content,
                likes_count: post.likes_count,
                comments_count: post.comments_count,
                reposts_count: post.reposts_count,
                created_at: post.created_at,
                user: {
                  id: post.user.id,
                  username: post.user.username,
                  avatar_url: post.user.user_profile&.avatar_url
                },
                visibility: post.visibility,
                images: post.post_images.map { |img| { url: img.image_url } },
                primary_category: post.primary_category ? { id: post.primary_category.id, name: post.primary_category.name, color: post.primary_category.color } : nil,
                feed_item_key: "post-#{post.id}"
              }
            end,
            meta: pagination_meta(@posts).merge(per_page: @posts.limit_value)
          }
        end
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
