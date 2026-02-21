class ConversationChannel < ApplicationCable::Channel
  def subscribed
    conversation = Conversation.find(params[:conversation_id])
    participant = conversation.conversation_participants.find_by(user_id: current_user.id, left_at: nil)

    if participant
      stream_for conversation
    else
      reject
    end
  end

  def unsubscribed
    stop_all_streams
  end

  # Typing indicator
  def typing(data)
    conversation = Conversation.find(params[:conversation_id])
    ConversationChannel.broadcast_to(conversation, {
      type: 'typing',
      user_id: current_user.id,
      username: current_user.username,
      typing: data['typing']
    })
  end
end
