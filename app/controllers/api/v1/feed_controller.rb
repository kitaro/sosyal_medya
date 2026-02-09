module Api
  module V1
    class FeedController < ApplicationController
      before_action :authenticate_user!

      RAW_LIMIT = 80
      PAGE_SIZE = 20

      def following
        posts = Post
          .includes(:primary_category, :post_images, :post_media, user: :user_profile)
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
          .includes(:primary_category, :post_images, :post_media, user: :user_profile)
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
        # Batch preload: liked/bookmarked durumlarini tek sorguda al
        post_ids = posts.map(&:id)
        liked_ids = Like.where(user_id: current_user.id, post_id: post_ids).pluck(:post_id).to_set
        bookmarked_ids = Bookmark.where(user_id: current_user.id, post_id: post_ids).pluck(:post_id).to_set

        render json: {
          posts: posts.map { |p| post_json(p, liked_ids, bookmarked_ids) },
          meta: pagination_meta(posts)
        }
      end

      def post_json(post, liked_ids, bookmarked_ids)
        {
          id: post.id,
          content: post.content,
          visibility: post.visibility,
          likes_count: post.likes_count,
          comments_count: post.comments_count,
          reposts_count: post.reposts_count,
          created_at: post.created_at,
          liked_by_current_user: liked_ids.include?(post.id),
          bookmarked_by_current_user: bookmarked_ids.include?(post.id),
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
    end
  end
end
