module Api
  module V1
    class NotificationsController < ApplicationController
      # GET /api/v1/notifications
      def index
        @notifications = current_user.notifications_received
                                    .joins(:actor)
                                    .where(users: { account_status: 'active' })
                                    .includes(:notifiable, actor: [:user_profile, :user_preference])
                                    .recent
                                    .page(params[:page])
                                    .per(20)

        related_posts_map = preload_related_posts(@notifications)

        render json: {
          notifications: @notifications.map { |n| notification_json(n, related_posts_map) },
          unread_count: current_user.unread_notifications_count,
          meta: pagination_meta(@notifications)
        }
      end

      # POST /api/v1/notifications/:id/read
      def mark_as_read
        @notification = current_user.notifications_received.find(params[:id])
        @notification.mark_as_read!
        current_user.invalidate_unread_notifications_cache!

        render json: { message: 'Notification marked as read' }
      end

      # GET /api/v1/notifications/:id
      def show
        @notification = current_user.notifications_received
                                    .includes(:notifiable, actor: [:user_profile, :user_preference])
                                    .find(params[:id])
        related_posts_map = preload_related_posts([@notification])
        render json: { notification: notification_json(@notification, related_posts_map) }
      end

      # GET /api/v1/notifications/unread_count
      def unread_count
        render json: { unread_count: current_user.unread_notifications_count }
      end

      # POST /api/v1/notifications/read_all
      def mark_all_as_read
        current_user.notifications_received.unread.update_all(read_at: Time.current)
        current_user.invalidate_unread_notifications_cache!

        render json: { message: 'All notifications marked as read' }
      end

      private

      def notification_json(notification, related_posts_map = {})
        data = {
          id: notification.id,
          notification_type: notification.notification_type,
          content: notification.content,
          read_at: notification.read_at,
          created_at: notification.created_at,
          actor: serialize_user_mini(notification.actor)
        }

        post = related_posts_map[notification.id]
        if post
          data[:post] = {
            short_code: post.short_code,
            username: post.user.username,
            excerpt: post.deleted? ? nil : post.content&.truncate(100),
            is_deleted: post.deleted?
          }
        end

        data
      end

      # Tüm bildirimlerin ilişkili postlarını tek seferde yükle (N+1 önleme)
      def preload_related_posts(notifications)
        notifs = notifications.to_a

        # Post tipindeki notifiable'lar → direkt post ID
        direct_post_ids = notifs.select { |n| n.notifiable_type == 'Post' }.map(&:notifiable_id)

        # Like/Comment → post_id üzerinden
        like_comment_notifs = notifs.select { |n| %w[Like Comment].include?(n.notifiable_type) }
        like_ids = like_comment_notifs.select { |n| n.notifiable_type == 'Like' }.map(&:notifiable_id)
        comment_ids = like_comment_notifs.select { |n| n.notifiable_type == 'Comment' }.map(&:notifiable_id)

        # Repost → original_post_id üzerinden
        repost_ids = notifs.select { |n| n.notifiable_type == 'Repost' }.map(&:notifiable_id)

        # Batch yükleme
        like_post_map = Like.where(id: like_ids).pluck(:id, :post_id).to_h if like_ids.any?
        comment_post_map = Comment.where(id: comment_ids).pluck(:id, :post_id).to_h if comment_ids.any?
        repost_post_map = Repost.where(id: repost_ids).pluck(:id, :original_post_id).to_h if repost_ids.any?

        # Tüm post ID'lerini topla
        all_post_ids = direct_post_ids.dup
        all_post_ids.concat(like_post_map&.values || [])
        all_post_ids.concat(comment_post_map&.values || [])
        all_post_ids.concat(repost_post_map&.values || [])
        all_post_ids.uniq!

        # Tek sorguda tüm postları yükle
        posts_map = Post.with_deleted.includes(user: :user_profile).where(id: all_post_ids).index_by(&:id)

        # notification_id → post mapping
        result = {}
        notifs.each do |n|
          post_id = case n.notifiable_type
                    when 'Post' then n.notifiable_id
                    when 'Like' then like_post_map&.dig(n.notifiable_id)
                    when 'Comment' then comment_post_map&.dig(n.notifiable_id)
                    when 'Repost' then repost_post_map&.dig(n.notifiable_id)
                    end
          result[n.id] = posts_map[post_id] if post_id
        end

        result
      end
    end
  end
end
