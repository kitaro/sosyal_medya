module Api
  module V1
    class BookmarksController < ApplicationController
      # GET /api/v1/bookmarks
      def index
        @bookmarks = current_user.bookmarks
                                .includes(post: [:user, :primary_category])
                                .recent
                                .page(params[:page])
                                .per(20)

        if params[:collection].present?
          @bookmarks = @bookmarks.in_collection(params[:collection])
        end

        render json: {
          bookmarks: @bookmarks.map { |b| bookmark_json(b) },
          collections: Bookmark.collections_for_user(current_user),
          meta: pagination_meta(@bookmarks)
        }
      end

      # POST /api/v1/posts/:post_id/bookmark
      def create
        @post = Post.find(params[:post_id])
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
            user: {
              username: bookmark.post.user.username
            }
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
