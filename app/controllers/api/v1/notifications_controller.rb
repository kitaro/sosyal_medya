module Api
  module V1
    class NotificationsController < ApplicationController
      # GET /api/v1/notifications
      def index
        @notifications = current_user.notifications_received
                                    .joins(:actor)
                                    .where(users: { account_status: 'active' })
                                    .includes(:notifiable, actor: :user_profile)
                                    .recent
                                    .page(params[:page])
                                    .per(20)

        render json: {
          notifications: @notifications.map { |n| notification_json(n) },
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
        @notification = current_user.notifications_received.find(params[:id])
        render json: { notification: notification_json(@notification) }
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

      def notification_json(notification)
        data = {
          id: notification.id,
          notification_type: notification.notification_type,
          content: notification.content,
          read_at: notification.read_at,
          created_at: notification.created_at,
          actor: serialize_user_mini(notification.actor)
        }

        post = related_post(notification)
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

      def related_post(notification)
        case notification.notifiable_type
        when 'Post'
          Post.with_deleted.find_by(id: notification.notifiable_id)
        when 'Like', 'Comment'
          notification.notifiable&.post
        when 'Repost'
          notification.notifiable&.original_post
        end
      end
    end
  end
end
