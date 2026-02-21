module ConversationSerializer
  private

  def serialize_conversation(conversation, current_user, unread_count: nil)
    participant = conversation.conversation_participants.find { |p| p.user_id == current_user.id }

    {
      id: conversation.id,
      is_group: conversation.is_group,
      group_name: conversation.group_name,
      participants: conversation.participants.map { |u| serialize_user_mini(u) },
      last_message: nil,
      unread_count: unread_count || unread_count_for(conversation, participant, current_user),
      muted: participant&.muted || false,
      updated_at: conversation.last_message_at || conversation.created_at
    }
  end

  def serialize_conversation_detail(conversation, current_user)
    serialize_conversation(conversation, current_user).merge(
      created_by_id: conversation.created_by_id,
      created_at: conversation.created_at
    )
  end

  def unread_count_for(conversation, participant, current_user)
    return 0 unless participant

    last_read = participant.last_read_at || Time.at(0)
    conversation.messages.where('messages.created_at > ?', last_read).where.not(sender_id: current_user.id).count
  end
end
