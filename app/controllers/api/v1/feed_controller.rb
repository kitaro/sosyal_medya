module Api
  module V1
    class FeedController < ApplicationController
      before_action :authenticate_user!

      RAW_LIMIT = 80
      PAGE_SIZE = 20

      def following
        posts = Post
          .from_active_users
          .includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile)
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
          .includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile)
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
        liked_ids, bookmarked_ids, reposted_ids = preload_current_user_state(posts, current_user)
        comments_map = preload_preview_comments(posts.map(&:id))
        broken_urls = preload_broken_urls(posts)

        render json: {
          posts: posts.map { |p|
            serialize_post(p,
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
          meta: pagination_meta(posts)
        }
      end
    end
  end
end
