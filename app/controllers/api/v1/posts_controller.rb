module Api
  module V1
    class PostsController < ApplicationController
      skip_before_action :authenticate_user!, only: [ :index, :show ]

      # GET /api/v1/posts (Feed)
      def index
        per_page = [[(params[:per_page] || 20).to_i, 1].max, 50].min
        page = [(params[:page] || 1).to_i, 1].max

        if current_user
          following_ids_array = Followship.where(follower_id: current_user.id, status: 'accepted').pluck(:followed_id)
          repost_user_ids = [current_user.id] + following_ids_array

          following_ids_sql = following_ids_array.empty? ? '0' : following_ids_array.map(&:to_i).join(',')
          repost_user_ids_sql = repost_user_ids.map(&:to_i).join(',')

          regular_sql = <<~SQL
            SELECT posts.id AS post_id, posts.created_at AS feed_time,
                   NULL::integer AS repost_user_id, NULL::varchar AS repost_username,
                   NULL::text AS repost_comment
            FROM posts
            WHERE (posts.user_id = #{current_user.id.to_i}
                   OR posts.visibility = 'public'
                   OR (posts.visibility = 'followers' AND posts.user_id IN (#{following_ids_sql})))
          SQL

          repost_sql = <<~SQL
            SELECT reposts.original_post_id AS post_id, reposts.created_at AS feed_time,
                   reposts.user_id AS repost_user_id, users.username AS repost_username,
                   reposts.comment AS repost_comment
            FROM reposts
            INNER JOIN users ON users.id = reposts.user_id
            INNER JOIN posts ON posts.id = reposts.original_post_id
            WHERE reposts.user_id IN (#{repost_user_ids_sql})
          SQL

          source_sql = "(#{regular_sql}) UNION ALL (#{repost_sql})"
          total_count = ActiveRecord::Base.connection.select_value("SELECT COUNT(*) FROM (#{source_sql}) AS feed").to_i

          offset = (page - 1) * per_page
          feed_rows = ActiveRecord::Base.connection.select_all("#{source_sql} ORDER BY feed_time DESC LIMIT #{per_page} OFFSET #{offset}").to_a

          post_ids, posts_map = load_posts_from_feed_rows(feed_rows)
          liked_ids, bookmarked_ids, reposted_ids = preload_current_user_state_from_ids(post_ids, current_user)
          following_ids_set = following_ids_array.to_set
          comments_map = preload_preview_comments(post_ids)

          render json: {
            posts: feed_rows.filter_map do |row|
              post = posts_map[row['post_id']]
              next unless post
              serialize_feed_row(post, row, liked_ids: liked_ids, bookmarked_ids: bookmarked_ids,
                                reposted_ids: reposted_ids, following_ids: following_ids_set,
                                preview_comments_map: comments_map)
            end,
            meta: raw_pagination_meta(page, per_page, total_count)
          }
        else
          @posts = Post.visible_to_public
                       .includes(:primary_category, :post_images, :post_media, user: :user_profile)
                       .recent
                       .page(page)
                       .per(per_page)

          empty_set = Set.new
          comments_map = preload_preview_comments(@posts.map(&:id))
          render json: {
            posts: @posts.map do |post|
              row = { 'post_id' => post.id, 'repost_user_id' => nil }
              serialize_feed_row(post, row, liked_ids: empty_set, bookmarked_ids: empty_set, reposted_ids: {},
                                preview_comments_map: comments_map)
            end,
            meta: pagination_meta(@posts).merge(per_page: @posts.limit_value)
          }
        end
      end

      # GET /api/v1/posts/:id
      def show
        @post = Post.includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile).find_by_short_code_or_id!(params[:id])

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

        ActiveRecord::Base.transaction do
          @post.save!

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
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # PATCH /api/v1/posts/:id
      def update
        @post = Post.find_by_short_code_or_id!(params[:id])
        authorize @post

        ActiveRecord::Base.transaction do
          @post.update!(post_params)

          if params.key?(:images)
            @post.post_images.destroy_all
            Array(params[:images]).first(4).each_with_index do |image, index|
              @post.post_images.create!(image_url: image[:url], position: image[:position] || index)
            end
          end
        end

        @post.reload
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
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # DELETE /api/v1/posts/:id
      def destroy
        @post = Post.find_by_short_code_or_id!(params[:id])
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
