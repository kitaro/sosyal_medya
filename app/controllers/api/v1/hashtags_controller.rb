module Api
  module V1
    class HashtagsController < ApplicationController
      skip_before_action :authenticate_user!, only: [:show]

      # GET /api/v1/hashtags/:name
      def show
        @hashtag = Hashtag.find_by!(name: params[:name].downcase(:turkic))

        posts = @hashtag.posts
                        .visible_to_public
                        .feed_includes
                        .recent
                        .page(params[:page])
                        .per(20)

        if current_user
          blocked_ids = current_user.blocked_user_ids
          posts = posts.where.not(user_id: blocked_ids) if blocked_ids.any?
        end

        liked_ids, bookmarked_ids, reposted_ids = preload_current_user_state(posts, current_user)
        comments_map = preload_preview_comments(posts.map(&:id))
        broken_urls = preload_broken_urls(posts)

        render json: {
          hashtag: serialize_hashtag(@hashtag),
          posts: posts.map { |p|
            serialize_post(p,
              include_category: true,
              include_media: true,
              liked_post_ids: liked_ids,
              bookmarked_post_ids: bookmarked_ids,
              reposted_post_ids: reposted_ids,
              include_current_user_state: true,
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
