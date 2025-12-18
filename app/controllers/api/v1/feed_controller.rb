module Api
  module V1
    class FeedController < ApplicationController
      before_action :authenticate_user!

      RAW_LIMIT = 80
      PAGE_SIZE = 20

      def following
        posts = Post
          .includes(:user, :primary_category, :post_images, :post_media)
          .where(user_id: current_user.following.select(:id))
          .where("visibility IN ('public', 'followers')")
          .order(created_at: :desc)
          .page(params[:page])
          .per(20)

        render_feed(posts)
      end

      def discover
        followed_ids = current_user.following.select(:id)

        raw_posts = Post
          .visible_to_public
          .where.not(user_id: followed_ids)
          .where.not(user_id: current_user.id)
          .includes(:user, :primary_category, :post_images, :post_media)
          .discover_window
          .discover_score
          .soft_random
          .limit(RAW_LIMIT)

        filtered = Feed::PostInterleaver.call(raw_posts.to_a)

        paged = Kaminari.paginate_array(filtered)
                        .page(params[:page])
                        .per(PAGE_SIZE)

        render_feed(paged)
      end

      private

      def render_feed(posts)
        render json: {
          posts: posts.map { |p| post_json(p) },
          meta: pagination_meta(posts)
        }
      end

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
