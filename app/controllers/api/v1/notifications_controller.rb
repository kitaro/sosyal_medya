module Api
  module V1
    class NotificationsController < ApplicationController
      # GET /api/v1/notifications
      def index
        @notifications = current_user.notifications_received
                                    .includes(:actor, :notifiable)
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

        render json: { message: 'Notification marked as read' }
      end

      # POST /api/v1/notifications/read_all
      def mark_all_as_read
        current_user.notifications_received.unread.update_all(read_at: Time.current)

        render json: { message: 'All notifications marked as read' }
      end

      private

      def notification_json(notification)
        {
          id: notification.id,
          type: notification.notification_type,
          content: notification.content,
          read: notification.read?,
          created_at: notification.created_at,
          actor: {
            id: notification.actor.id,
            username: notification.actor.username,
            avatar_url: notification.actor.profile.avatar_url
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
