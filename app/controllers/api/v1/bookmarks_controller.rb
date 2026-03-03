module Api
  module V1
    class BookmarksController < ApplicationController
      # GET /api/v1/bookmarks
      def index
        @bookmarks = current_user.bookmarks
                                .joins(post: :user)
                                .where(users: { account_status: 'active' })
                                .includes(post: [{ user: :user_profile }, :primary_category, :categories, :post_images, :post_media])
                                .recent
                                .page(params[:page])
                                .per(20)

        if params[:collection].present?
          @bookmarks = @bookmarks.in_collection(params[:collection])
        end

        posts = @bookmarks.map(&:post)
        liked_ids, bookmarked_ids, reposted_ids = preload_current_user_state(posts, current_user)
        comments_map = preload_preview_comments(posts.map(&:id))
        broken_urls = preload_broken_urls(posts)

        render json: {
          posts: posts.map { |post|
            serialize_post(post,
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
          meta: pagination_meta(@bookmarks)
        }
      end

      # POST /api/v1/posts/:id/bookmark
      def create
        @post = Post.find_by_short_code_or_id!(params[:id])

        unless @post.user.account_status == 'active'
          render json: { error: 'Post not found' }, status: :not_found
          return
        end

        @bookmark = current_user.bookmarks.build(
          post: @post,
          collection_name: params[:collection_name],
          notes: params[:notes]
        )

        if @bookmark.save
          render json: { message: 'Post bookmarked', bookmark: bookmark_json(@bookmark) }, status: :created
        else
          render json: { errors: @bookmark.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/posts/:id/bookmark
      def unbookmark
        @post = Post.find_by_short_code_or_id!(params[:id])
        @bookmark = current_user.bookmarks.find_by!(post: @post)
        @bookmark.destroy

        render json: { message: 'Bookmark removed' }
      end

      # DELETE /api/v1/bookmarks/:id
      def destroy
        @bookmark = current_user.bookmarks.find(params[:id])
        @bookmark.destroy

        render json: { message: 'Bookmark removed' }
      end

      private

      def bookmark_json(bookmark)
        {
          id: bookmark.id,
          collection_name: bookmark.collection_name,
          notes: bookmark.notes,
          created_at: bookmark.created_at,
          post: {
            id: bookmark.post.id,
            content: bookmark.post.content,
            user: serialize_user_mini(bookmark.post.user)
          }
        }
      end
    end
  end
end
