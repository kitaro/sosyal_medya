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

  def serialize_conversation_detail(conversation, current_user, unread_count: nil)
    last_msg = conversation.messages.order(created_at: :desc).first
    data = serialize_conversation(conversation, current_user, unread_count: unread_count).merge(
      created_by_id: conversation.created_by_id,
      created_at: conversation.created_at,
      last_message: last_msg ? serialize_message_compact(last_msg) : nil
    )

    # 1-1 konuşmalarda karşı tarafın DM ayarını kontrol et
    unless conversation.is_group
      other_user = conversation.participants.find { |u| u.id != current_user.id }
      data[:can_reply] = other_user ? can_dm?(other_user) : true
    else
      data[:can_reply] = true
    end

    data
  end

  def unread_count_for(conversation, participant, current_user)
    return 0 unless participant

    last_read = participant.last_read_at || Time.at(0)
    conversation.messages.where('messages.created_at > ?', last_read).where.not(sender_id: current_user.id).count
  end
end
