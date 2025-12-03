module Api
  module V1
    class FeedController < ApplicationController
      # GET /api/v1/feed/following
      def following
        @posts = Post.includes(:user, :primary_category, :post_images, :post_media)
                    .where(user_id: current_user.following.pluck(:id))
                    .where("visibility = 'public' OR visibility = 'followers'")
                    .recent
                    .page(params[:page])
                    .per(20)

        render json: {
          posts: @posts.map { |p| post_json(p) },
          meta: pagination_meta(@posts)
        }
      end

      # GET /api/v1/feed/discover
      def discover
        # Posts from users not followed, sorted by engagement
        followed_ids = current_user.following.pluck(:id)

        @posts = Post.visible_to_public
                    .where.not(user_id: followed_ids)
                    .where.not(user_id: current_user.id)
                    .includes(:user, :primary_category, :post_images, :post_media)
                    .order('(likes_count + comments_count * 2) DESC')
                    .where('created_at > ?', 7.days.ago)
                    .page(params[:page])
                    .per(20)

        render json: {
          posts: @posts.map { |p| post_json(p) },
          meta: pagination_meta(@posts)
        }
      end

      private

      def post_json(post)
        {
          id: post.id,
          content: post.content,
          visibility: post.visibility,
          likes_count: post.likes_count,
          comments_count: post.comments_count,
          reposts_count: post.reposts_count,
          created_at: post.created_at,
          liked_by_current_user: post.liked_by?(current_user),
          bookmarked_by_current_user: post.bookmarked_by?(current_user),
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
          images: post.post_images.map { |img| { url: img.image_url } },
          media: post.post_media.map { |m| { type: m.media_type, url: m.media_url } }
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
