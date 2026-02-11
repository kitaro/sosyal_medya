module Api
  module V1
    class NotificationsController < ApplicationController
      # GET /api/v1/notifications
      def index
        @notifications = current_user.notifications_received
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
          actor: serialize_user_mini(notification.actor)
        }
      end
    end
  end
end
