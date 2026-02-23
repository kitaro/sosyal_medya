module Api
  module V1
    class ConversationsController < ApplicationController
      before_action :set_conversation, only: [:show, :update, :destroy, :read, :new_messages, :mute, :add_members, :remove_member, :accept, :reject]

      # GET /api/v1/conversations
      def index
        base = params[:filter] == 'requests' ? Conversation.requests_for_user(current_user) : Conversation.inbox_for_user(current_user)
        conversations = base
                                     .ordered
                                     .includes(conversation_participants: { user: :user_profile })
                                     .page(params[:page]).per(20)

        conv_ids = conversations.map(&:id)

        # Son mesajları tek sorguda yükle
        last_messages = Message.where(
          id: Message.select('DISTINCT ON (conversation_id) id')
                     .where(conversation_id: conv_ids)
                     .order(:conversation_id, created_at: :desc)
        ).includes(:sender).index_by(&:conversation_id)

        # Okunmamış sayıları tek sorguda hesapla (messages: [] include yerine)
        unread_counts = Message.joins(conversation: :conversation_participants)
                               .where(conversation_participants: { user_id: current_user.id, left_at: nil })
                               .where(conversation_id: conv_ids)
                               .where.not(sender_id: current_user.id)
                               .where(
                                 'messages.created_at > COALESCE(conversation_participants.last_read_at, ?)',
                                 Time.at(0)
                               )
                               .group(:conversation_id)
                               .count

        render json: {
          conversations: conversations.map { |c|
            conv = serialize_conversation(c, current_user, unread_count: unread_counts[c.id] || 0)
            conv[:last_message] = last_messages[c.id] ? serialize_message_compact(last_messages[c.id]) : nil
            conv
          },
          meta: pagination_meta(conversations)
        }
      end

      # POST /api/v1/conversations
      def create
        user_ids = Array(params[:user_ids]).map(&:to_i).uniq
        user_ids.reject! { |id| id == current_user.id }

        if user_ids.empty?
          render json: { error: 'At least one other user is required' }, status: :unprocessable_entity
          return
        end

        # Yeni hesap / e-posta doğrulanmamış kontrolü
        unless can_send_dm?
          render json: { error: 'dm_account_restricted' }, status: :forbidden
          return
        end

        target_users = User.active.where(id: user_ids).includes(:user_preference)
        if target_users.size != user_ids.size
          render json: { error: 'One or more users not found' }, status: :not_found
          return
        end

        # DM izin kontrolü
        target_users.each do |target|
          unless can_dm?(target)
            render json: { error: "#{target.username} does not accept messages from you" }, status: :forbidden
            return
          end
        end

        is_group = user_ids.size > 1

        # 1-1 DM: Mevcut konuşma varsa onu döndür
        unless is_group
          existing = Conversation.find_direct_between([current_user.id] + user_ids)
          if existing
            render json: {
              conversation: serialize_conversation_detail(existing, current_user)
            }
            return
          end
        end

        conversation = nil
        ActiveRecord::Base.transaction do
          conversation = Conversation.create!(
            is_group: is_group,
            group_name: is_group ? params[:group_name] : nil,
            created_by: current_user
          )

          # Katılımcıları ekle (kendisi dahil)
          ([current_user.id] + user_ids).each do |uid|
            is_self = uid == current_user.id
            needs_request = !is_group && !is_self && dm_needs_request?(target_users.find { |u| u.id == uid })

            conversation.conversation_participants.create!(
              user_id: uid,
              accepted_at: needs_request ? nil : Time.current
            )
          end
        end

        conversation.reload

        render json: {
          conversation: serialize_conversation_detail(conversation, current_user, unread_count: 0)
        }, status: :created
      end

      # GET /api/v1/conversations/:id
      def show
        # Mesajları paginated döndür
        messages = @conversation.messages
                                .includes(:sender, :message_images, message_reactions: :user)
                                .order(created_at: :desc)
                                .page(params[:page]).per(30)

        # Okundu işaretle + cache temizle
        participant = @conversation.conversation_participants.find_by(user_id: current_user.id)
        participant&.mark_as_read!
        Rails.cache.delete("user:#{current_user.id}:unread_dm_count")

        render json: {
          conversation: serialize_conversation_detail(@conversation, current_user, unread_count: 0),
          messages: messages.map { |m| serialize_message(m) },
          meta: pagination_meta(messages)
        }
      end

      # PATCH /api/v1/conversations/:id
      def update
        unless @conversation.is_group
          render json: { error: 'Only group conversations can be updated' }, status: :unprocessable_entity
          return
        end

        unless @conversation.created_by_id == current_user.id
          render json: { error: 'Only the group creator can update group info' }, status: :forbidden
          return
        end

        @conversation.update!(group_name: params[:group_name])

        render json: {
          conversation: serialize_conversation_detail(@conversation, current_user)
        }
      end

      # DELETE /api/v1/conversations/:id
      def destroy
        participant = @conversation.conversation_participants.find_by(user_id: current_user.id)

        unless participant
          render json: { error: 'You are not a participant of this conversation' }, status: :forbidden
          return
        end

        if @conversation.is_group
          # Sistem mesajı — left_at'tan önce olmalı (sender aktif katılımcı validasyonu)
          sys_msg = Message.create!(
            conversation: @conversation,
            sender: current_user,
            content: { action: 'user_left', username: current_user.username }.to_json,
            message_type: 'system'
          )

          # Gruptan ayrıl
          participant.update!(left_at: Time.current)

          ConversationChannel.broadcast_to(@conversation, {
            type: 'new_message',
            message: serialize_message(sys_msg)
          })
          ConversationChannel.broadcast_to(@conversation, {
            type: 'participant_left',
            user_id: current_user.id,
            username: current_user.username
          })
        else
          # 1-1: Konuşmayı tamamen sil
          @conversation.destroy!
        end

        render json: { message: 'Conversation deleted' }
      end

      # POST /api/v1/conversations/:id/read
      def read
        participant = @conversation.conversation_participants.find_by(user_id: current_user.id)
        participant&.mark_as_read!

        # Okundu bilgisini sadece ayar açıksa broadcast et
        if current_user.preference.show_read_receipts
          ConversationChannel.broadcast_to(@conversation, {
            type: 'read',
            user_id: current_user.id,
            read_at: Time.current
          })
        end

        Rails.cache.delete("user:#{current_user.id}:unread_dm_count")
        render json: { message: 'Marked as read' }
      end

      # GET /api/v1/conversations/:id/new_messages?since=<iso_timestamp>
      # Polling için hafif endpoint — sadece yeni mesajları döndürür
      def new_messages
        since = Time.parse(params[:since]) rescue nil
        return render(json: { messages: [] }) unless since

        msgs = @conversation.messages
                             .includes(:sender, :message_images, message_reactions: :user)
                             .where('messages.created_at > ?', since)
                             .order(created_at: :asc)
                             .limit(50)

        render json: { messages: msgs.map { |m| serialize_message(m) } }
      end

      # GET /api/v1/conversations/unread_count
      def unread_count
        total = Rails.cache.fetch("user:#{current_user.id}:unread_dm_count", expires_in: 2.minutes) do
          Message.joins(conversation: :conversation_participants)
                 .where(conversation_participants: { user_id: current_user.id, left_at: nil })
                 .where.not(conversation_participants: { accepted_at: nil })
                 .where.not(sender_id: current_user.id)
                 .where(
                   'messages.created_at > COALESCE(conversation_participants.last_read_at, ?)',
                   Time.at(0)
                 )
                 .count
        end

        render json: { unread_count: total }
      end

      # POST /api/v1/conversations/:id/add_members
      def add_members
        unless @conversation.is_group
          render json: { error: 'Can only add members to group conversations' }, status: :unprocessable_entity
          return
        end

        unless @conversation.created_by_id == current_user.id
          render json: { error: 'Only the group creator can add members' }, status: :forbidden
          return
        end

        user_ids = Array(params[:user_ids]).map(&:to_i).uniq
        user_ids.reject! { |id| id == current_user.id }

        if user_ids.empty?
          render json: { error: 'At least one user is required' }, status: :unprocessable_entity
          return
        end

        target_users = User.active.where(id: user_ids).includes(:user_preference, :user_profile)
        if target_users.size != user_ids.size
          render json: { error: 'One or more users not found' }, status: :not_found
          return
        end

        target_users.each do |target|
          unless can_dm?(target)
            render json: { error: "#{target.username} does not accept messages from you" }, status: :forbidden
            return
          end
        end

        added_users = []
        system_messages = []
        active_ids = @conversation.conversation_participants.where(left_at: nil).pluck(:user_id)

        ActiveRecord::Base.transaction do
          target_users.each do |target|
            next if active_ids.include?(target.id)

            # Daha önce ayrılmış mı?
            existing = @conversation.conversation_participants.find_by(user_id: target.id)
            if existing
              existing.update!(left_at: nil, accepted_at: Time.current)
            else
              @conversation.conversation_participants.create!(user_id: target.id, accepted_at: Time.current)
            end

            sys_msg = Message.create!(
              conversation: @conversation,
              sender: current_user,
              content: { action: 'user_added', username: target.username }.to_json,
              message_type: 'system'
            )

            added_users << target
            system_messages << sys_msg
          end
        end

        system_messages.each do |msg|
          ConversationChannel.broadcast_to(@conversation, {
            type: 'new_message',
            message: serialize_message(msg)
          })
        end

        added_users.each do |u|
          ConversationChannel.broadcast_to(@conversation, {
            type: 'participant_added',
            user: serialize_user_mini(u)
          })
        end

        @conversation.reload
        render json: {
          conversation: serialize_conversation_detail(@conversation, current_user)
        }
      end

      # POST /api/v1/conversations/:id/remove_member
      def remove_member
        unless @conversation.is_group
          render json: { error: 'Can only remove members from group conversations' }, status: :unprocessable_entity
          return
        end

        unless @conversation.created_by_id == current_user.id
          render json: { error: 'Only the group creator can remove members' }, status: :forbidden
          return
        end

        user_id = params[:user_id].to_i
        if user_id == current_user.id
          render json: { error: 'Cannot remove yourself' }, status: :unprocessable_entity
          return
        end

        participant = @conversation.conversation_participants.find_by(user_id: user_id, left_at: nil)
        unless participant
          render json: { error: 'User is not an active member' }, status: :not_found
          return
        end

        removed_user = participant.user

        # Sistem mesajı — left_at'tan önce (sender aktif katılımcı validasyonu)
        sys_msg = Message.create!(
          conversation: @conversation,
          sender: current_user,
          content: { action: 'user_removed', username: removed_user.username }.to_json,
          message_type: 'system'
        )

        participant.update!(left_at: Time.current)

        ConversationChannel.broadcast_to(@conversation, {
          type: 'new_message',
          message: serialize_message(sys_msg)
        })
        ConversationChannel.broadcast_to(@conversation, {
          type: 'participant_removed',
          user_id: removed_user.id,
          username: removed_user.username
        })

        render json: { message: 'Member removed' }
      end

      # POST /api/v1/conversations/:id/accept
      def accept
        participant = @conversation.conversation_participants.find_by!(user_id: current_user.id)

        if participant.accepted_at.present?
          render json: { error: 'Already accepted' }, status: :unprocessable_entity
          return
        end

        participant.accept!
        Rails.cache.delete("user:#{current_user.id}:unread_dm_request_count")

        render json: {
          conversation: serialize_conversation_detail(@conversation, current_user)
        }
      end

      # POST /api/v1/conversations/:id/reject
      def reject
        participant = @conversation.conversation_participants.find_by!(user_id: current_user.id)

        if participant.accepted_at.present?
          render json: { error: 'Already accepted' }, status: :unprocessable_entity
          return
        end

        participant.update!(left_at: Time.current)
        Rails.cache.delete("user:#{current_user.id}:unread_dm_request_count")

        render json: { message: 'Request rejected' }
      end

      # GET /api/v1/conversations/request_count
      def request_count
        count = Rails.cache.fetch("user:#{current_user.id}:unread_dm_request_count", expires_in: 2.minutes) do
          Conversation.requests_for_user(current_user).count
        end

        render json: { request_count: count }
      end

      # POST /api/v1/conversations/:id/mute
      def mute
        participant = @conversation.conversation_participants.find_by!(user_id: current_user.id)
        participant.update!(muted: !participant.muted)

        render json: { muted: participant.muted }
      end

      private

      def set_conversation
        @conversation = Conversation.for_user(current_user)
                                     .includes(conversation_participants: { user: :user_profile })
                                     .find(params[:id])
      end

      # Alıcı göndericyi takip etmiyorsa mesaj isteği olarak işaretle
      def dm_needs_request?(target_user)
        !target_user.following?(current_user)
      end

    end
  end
end
