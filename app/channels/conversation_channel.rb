class ConversationChannel < ApplicationCable::Channel
  def subscribed
    conversation = Conversation.find(params[:conversation_id])
    participant = conversation.conversation_participants.find_by(user_id: current_user.id, left_at: nil)

    if participant
      @conversation = conversation
      stream_for conversation
    else
      reject
    end
  end

  def unsubscribed
    @conversation = nil
    stop_all_streams
  end

  # Typing indicator — only broadcast if user has typing indicator enabled
  # @conversation subscribed'da cache'lendi (her tuş vuruşunda 2 sorgu tasarrufu)
  def typing(data)
    return unless @conversation
    return unless current_user.preference&.show_typing_indicator

    ConversationChannel.broadcast_to(@conversation, {
      type: 'typing',
      user_id: current_user.id,
      username: current_user.username,
      typing: !!data['typing']
    })
  end
end
