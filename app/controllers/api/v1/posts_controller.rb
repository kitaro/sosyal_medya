module Api
  module V1
    class PostsController < ApplicationController
      include FeedQuery
      skip_before_action :authenticate_user!, only: [ :index, :show ]
      after_action :verify_authorized, except: [ :index, :show, :pin, :unpin ]

      # GET /api/v1/posts (Feed)
      def index
        page, per_page = sanitize_feed_params

        if current_user
          following_ids_array = Followship.where(follower_id: current_user.id, status: 'accepted').pluck(:followed_id)
          repost_user_ids = [current_user.id] + following_ids_array

          blocked_ids = current_user.blocked_user_ids
          regular_sql = build_feed_regular_sql(current_user_id: current_user.id, following_ids: following_ids_array.presence || [0], blocked_user_ids: blocked_ids)
          repost_sql = build_repost_sql(user_ids: repost_user_ids, blocked_user_ids: blocked_ids)

          source_sql = "(#{regular_sql}) UNION ALL (#{repost_sql})"
          feed_rows, has_next_page = execute_feed_query(source_sql, page: page, per_page: per_page)

          post_ids, posts_map = load_posts_from_feed_rows(feed_rows)
          liked_ids, bookmarked_ids, reposted_ids = preload_current_user_state_from_ids(post_ids, current_user)
          following_ids_set = following_ids_array.to_set
          comments_map = preload_preview_comments(post_ids)
          broken_urls = preload_broken_urls(posts_map.values)

          render json: {
            posts: feed_rows.filter_map do |row|
              post = posts_map[row['post_id']]
              next unless post
              next if post.deleted? && row['repost_user_id'].blank?
              serialize_feed_row(post, row, liked_ids: liked_ids, bookmarked_ids: bookmarked_ids,
                                reposted_ids: reposted_ids, following_ids: following_ids_set,
                                preview_comments_map: comments_map, broken_url_set: broken_urls)
            end,
            meta: feed_pagination_meta(page, per_page, has_next_page)
          }
        else
          @posts = Post.visible_to_public
                       .feed_includes
                       .recent
                       .page(page)
                       .per(per_page)

          empty_set = Set.new
          comments_map = preload_preview_comments(@posts.map(&:id))
          broken_urls = preload_broken_urls(@posts.to_a)
          render json: {
            posts: @posts.map do |post|
              row = { 'post_id' => post.id, 'repost_user_id' => nil }
              serialize_feed_row(post, row, liked_ids: empty_set, bookmarked_ids: empty_set, reposted_ids: {},
                                preview_comments_map: comments_map, broken_url_set: broken_urls)
            end,
            meta: pagination_meta(@posts).merge(per_page: @posts.limit_value)
          }
        end
      end

      # GET /api/v1/posts/:id
      def show
        @post = Post.includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile).find_by_short_code_or_id!(params[:id])

        unless @post.user.account_status == 'active'
          render json: { error: "Post not found" }, status: :not_found
          return
        end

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
            include_current_user_state: true,
            include_views_count: true
          )
        }
      end

      # POST /api/v1/posts
      def create
        authorize Post

        # Senkron yerel filtre kontrolü — küfür/nefret söylemi varsa hemen reddet
        local_check = ContentModerationService.quick_check(params.dig(:post, :content))
        if local_check.flagged?
          return render json: { error: 'content_moderated', reason: local_check.reason }, status: :unprocessable_entity
        end

        @post = current_user.posts.build(post_params)

        ActiveRecord::Base.transaction do
          @post.save!

          # Handle images (max 4)
          if params[:images].present?
            Array(params[:images]).first(4).each_with_index do |image, index|
              url = image[:url].to_s
              unless valid_upload_url?(url)
                raise ActiveRecord::Rollback, "Invalid image URL"
              end
              @post.post_images.create!(image_url: url, position: image[:position] || index)
            end
          end

          # Handle additional categories
          if params[:category_ids].present?
            params[:category_ids].each do |category_id|
              @post.post_categories.create!(category_id: category_id)
            end
          end
        end

        HashtagService.sync(@post)

        NotifyMentionsJob.perform_later(
          text: @post.content, actor_id: current_user.id,
          notifiable_type: 'Post', notifiable_id: @post.id
        )

        ModerationJob.perform_later(@post.id)

        if (url = extract_first_url(@post.content))
          FetchLinkPreviewJob.perform_later(@post.id, url)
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
        }, status: :created
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # PATCH /api/v1/posts/:id
      def update
        @post = Post.find_by_short_code_or_id!(params[:id])
        authorize @post

        local_check = ContentModerationService.quick_check(params.dig(:post, :content))
        if local_check.flagged?
          return render json: { error: 'content_moderated', reason: local_check.reason }, status: :unprocessable_entity
        end

        ActiveRecord::Base.transaction do
          @post.is_edited = true
          @post.update!(post_params)

          if params.key?(:images)
            @post.post_images.destroy_all
            Array(params[:images]).first(4).each_with_index do |image, index|
              @post.post_images.create!(image_url: image[:url], position: image[:position] || index)
            end
          end

          if params.key?(:category_ids)
            @post.post_categories.destroy_all
            Array(params[:category_ids]).each do |category_id|
              @post.post_categories.create!(category_id: category_id)
            end
          end
        end

        HashtagService.sync(@post)

        NotifyRepostersJob.perform_later(post_id: @post.id, actor_id: current_user.id, type: 'post_edited') if @post.reposts.exists?

        ModerationJob.perform_later(@post.id)

        @post.reload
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
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # DELETE /api/v1/posts/:id
      def destroy
        @post = Post.find_by_short_code_or_id!(params[:id])
        authorize @post

        NotifyRepostersJob.perform_later(post_id: @post.id, actor_id: current_user.id, type: 'post_deleted') if @post.reposts.exists?

        @post.soft_delete!
        render json: { message: "Post deleted successfully" }
      end

      # POST /api/v1/posts/:id/pin
      def pin
        @post = Post.find_by_short_code_or_id!(params[:id])
        return render json: { error: 'Unauthorized' }, status: :forbidden unless current_user&.id == @post.user_id

        @post.pin!
        render json: { message: 'Post pinned', pinned_at: @post.pinned_at }
      end

      # DELETE /api/v1/posts/:id/pin
      def unpin
        @post = Post.find_by_short_code_or_id!(params[:id])
        return render json: { error: 'Unauthorized' }, status: :forbidden unless current_user&.id == @post.user_id

        @post.unpin!
        render json: { message: 'Post unpinned' }
      end

      private

      def post_params
        params.require(:post).permit(:content, :primary_category_id, :visibility)
      end

      def extract_first_url(text)
        text&.match(%r{https?://[^\s<]+})&.[](0)
      end
    end
  end
end
