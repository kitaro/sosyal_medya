module Api
  module V1
    class MessageReactionsController < ApplicationController
      before_action :set_message

      # POST /api/v1/messages/:message_id/reactions
      def create
        return unless check_reaction_rate_limit!

        conversation = @message.conversation

        # Aynı emoji zaten varsa — toggle (kaldır)
        existing_same = @message.message_reactions.find_by(user_id: current_user.id, emoji: params[:emoji])
        if existing_same
          existing_same.destroy!
          ConversationChannel.broadcast_to(conversation, {
            type: 'reaction_removed',
            message_id: @message.id,
            reaction: { emoji: params[:emoji], user_id: current_user.id, username: current_user.username }
          })
          render json: { message: 'Reaction removed' }
          return
        end

        # Farklı emoji varsa — öncekini sil, yenisini ekle (mesaj başına tek emoji)
        previous = @message.message_reactions.find_by(user_id: current_user.id)
        if previous
          old_emoji = previous.emoji
          previous.destroy!
          ConversationChannel.broadcast_to(conversation, {
            type: 'reaction_removed',
            message_id: @message.id,
            reaction: { emoji: old_emoji, user_id: current_user.id, username: current_user.username }
          })
        end

        reaction = @message.message_reactions.create!(user_id: current_user.id, emoji: params[:emoji])

        ConversationChannel.broadcast_to(conversation, {
          type: 'reaction_added',
          message_id: @message.id,
          reaction: { emoji: reaction.emoji, user_id: current_user.id, username: current_user.username }
        })

        render json: { reaction: { emoji: reaction.emoji, user_id: current_user.id } }, status: :created
      rescue ActiveRecord::RecordNotUnique
        render json: { message: 'Reaction already exists' }, status: :ok
      end

      # DELETE /api/v1/messages/:message_id/reactions
      def destroy
        conversation = @message.conversation
        reaction = @message.message_reactions.find_by(user_id: current_user.id, emoji: params[:emoji])

        unless reaction
          render json: { error: 'Reaction not found' }, status: :not_found
          return
        end

        reaction.destroy!

        # ActionCable broadcast
        ConversationChannel.broadcast_to(conversation, {
          type: 'reaction_removed',
          message_id: @message.id,
          reaction: { emoji: params[:emoji], user_id: current_user.id, username: current_user.username }
        })

        render json: { message: 'Reaction removed' }
      end

      private

      MAX_REACTIONS_PER_MINUTE = 30

      def check_reaction_rate_limit!
        cache_key = "reaction_rate:#{current_user.id}"
        count = Rails.cache.increment(cache_key, 1, expires_in: 1.minute)

        if count > MAX_REACTIONS_PER_MINUTE
          render json: { error: 'rate_limited' }, status: :too_many_requests
          return false
        end

        true
      end

      def set_message
        @message = Message.joins(conversation: :conversation_participants)
                          .where(conversation_participants: { user_id: current_user.id, left_at: nil })
                          .find(params[:message_id])
      end
    end
  end
end
