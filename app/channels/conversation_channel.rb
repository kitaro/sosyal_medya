class ConversationChannel < ApplicationCable::Channel
  def subscribed
    conversation = Conversation.find(params[:conversation_id])
    participant = conversation.conversation_participants.find_by(user_id: current_user.id, left_at: nil)

    if participant
      @conversation = conversation
      @typing_enabled = current_user.preference&.show_typing_indicator || false
      stream_for conversation
      logger.info "[ConversationChannel] Subscribed: user_id=#{current_user.id}, conversation_id=#{conversation.id}"
    else
      logger.warn "[ConversationChannel] Rejected: user_id=#{current_user.id}, conversation_id=#{conversation.id} — not a participant"
      reject
    end
  rescue ActiveRecord::RecordNotFound => e
    logger.warn "[ConversationChannel] Rejected: conversation not found — #{e.message}"
    reject
  end

  def unsubscribed
    @conversation = nil
    stop_all_streams
  end

  # Typing indicator — only broadcast if user has typing indicator enabled
  # @conversation ve @typing_enabled subscribed'da cache'lendi
  def typing(data)
    return unless @conversation
    return unless @typing_enabled

    ConversationChannel.broadcast_to(@conversation, {
      type: 'typing',
      user_id: current_user.id,
      username: current_user.username,
      typing: !!data['typing']
    })
  end
end
