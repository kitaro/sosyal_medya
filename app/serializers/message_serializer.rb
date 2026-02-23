module MessageSerializer
  private

  def serialize_message(message)
    if message.deleted?
      return {
        id: message.id,
        conversation_id: message.conversation_id,
        sender: serialize_user_mini(message.sender),
        content: nil,
        message_type: message.message_type,
        images: [],
        reactions: [],
        is_deleted: true,
        created_at: message.created_at
      }
    end

    {
      id: message.id,
      conversation_id: message.conversation_id,
      sender: serialize_user_mini(message.sender),
      content: message.content,
      message_type: message.message_type,
      images: message.message_images.map { |img| { id: img.id, url: img.image_url, position: img.position } },
      reactions: serialize_reactions(message.message_reactions),
      is_deleted: false,
      created_at: message.created_at
    }
  end

  def serialize_message_compact(message)
    return nil unless message

    if message.deleted?
      return {
        id: message.id,
        content: nil,
        sender_id: message.sender_id,
        message_type: message.message_type,
        is_deleted: true,
        created_at: message.created_at
      }
    end

    {
      id: message.id,
      content: message.content&.truncate(100),
      sender_id: message.sender_id,
      message_type: message.message_type,
      is_deleted: false,
      created_at: message.created_at
    }
  end

  def serialize_reactions(reactions)
    reactions.group_by(&:emoji).map do |emoji, rxns|
      { emoji: emoji, count: rxns.size, user_ids: rxns.map(&:user_id), usernames: rxns.map { |r| r.user.username } }
    end
  end
end
