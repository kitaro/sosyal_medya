module Api
  module V1
    class ConversationMessagesController < ApplicationController
      before_action :set_conversation, only: [:create]

      # POST /api/v1/conversations/:conversation_id/messages
      def create
        participant = @conversation.conversation_participants.find_by(user_id: current_user.id, left_at: nil)

        unless participant
          render json: { error: 'You are not a participant of this conversation' }, status: :forbidden
          return
        end

        # Yeni hesap / e-posta doğrulanmamış kontrolü
        unless can_send_dm?
          render json: { error: 'dm_account_restricted' }, status: :forbidden
          return
        end

        # 1-1 konuşmalarda karşı tarafın DM ayarını kontrol et
        unless @conversation.is_group
          other_user = @conversation.participants.where.not(id: current_user.id).first
          if other_user && !can_dm?(other_user)
            render json: { error: 'dm_restricted', message: "#{other_user.username} does not accept messages from you" }, status: :forbidden
            return
          end
        end

        # Per-user per-conversation rate limit: 10 mesaj / dakika
        return unless check_message_rate_limit!

        message = @conversation.messages.build(
          sender: current_user,
          content: message_params[:content],
          message_type: message_params[:image_urls].present? ? 'image' : 'text'
        )

        ActiveRecord::Base.transaction do
          message.save!

          # Görselleri ekle (max 4)
          if message_params[:image_urls].present?
            Array(message_params[:image_urls]).first(4).each_with_index do |url, index|
              unless valid_upload_url?(url.to_s)
                raise ActiveRecord::Rollback, "Invalid image URL"
              end
              message.message_images.create!(image_url: url, position: index)
            end
          end
        end

        message.reload

        serialized = serialize_message(message)

        # ActionCable: Konuşma kanalına broadcast
        ConversationChannel.broadcast_to(@conversation, {
          type: 'new_message',
          message: serialized
        })

        # Diğer katılımcılara bildirim (muted olanları atla)
        @conversation.conversation_participants.active.where.not(user_id: current_user.id).each do |cp|
          # DM unread count cache invalidate (muted olsa da sayacı güncelle)
          Rails.cache.delete("user:#{cp.user_id}:unread_dm_count")

          # Pending request ise request count cache'ini de invalidate et
          if cp.pending?
            Rails.cache.delete("user:#{cp.user_id}:unread_dm_request_count")
          end

          next if cp.muted

          # Pending → new_dm_request, accepted → new_dm
          notification_type = cp.pending? ? 'new_dm_request' : 'new_dm'

          UserNotificationChannel.broadcast_to(cp.user, {
            type: notification_type,
            conversation_id: @conversation.id,
            message: serialize_message_compact(message)
          })
        end

        render json: { message: serialized }, status: :created
      end

      # DELETE /api/v1/messages/:id
      def destroy
        message = Message.joins(conversation: :conversation_participants)
                         .where(conversation_participants: { user_id: current_user.id, left_at: nil })
                         .find(params[:id])

        authorize message

        if message.deleted?
          render json: { error: 'Message already deleted' }, status: :unprocessable_entity
          return
        end

        conversation = message.conversation
        message.soft_delete!

        ConversationChannel.broadcast_to(conversation, {
          type: 'message_deleted',
          message_id: message.id
        })

        render json: { message: 'Message deleted' }
      end

      private

      def set_conversation
        @conversation = Conversation.for_user(current_user)
                                     .includes(conversation_participants: { user: :user_preference })
                                     .find(params[:conversation_id])
      end

      def message_params
        params.require(:message).permit(:content, image_urls: [])
      end

      MAX_MESSAGES_PER_MINUTE = 10

      def check_message_rate_limit!
        cache_key = "msg_rate:#{current_user.id}:#{@conversation.id}"
        count = Rails.cache.increment(cache_key, 1, expires_in: 1.minute)

        if count > MAX_MESSAGES_PER_MINUTE
          render json: { error: 'rate_limited' }, status: :too_many_requests
          return false
        end

        true
      end
    end
  end
end
