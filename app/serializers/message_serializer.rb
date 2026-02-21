module MessageSerializer
  private

  def serialize_message(message)
    {
      id: message.id,
      conversation_id: message.conversation_id,
      sender: serialize_user_mini(message.sender),
      content: message.content,
      message_type: message.message_type,
      images: message.message_images.map { |img| { id: img.id, url: img.image_url, position: img.position } },
      reactions: serialize_reactions(message.message_reactions),
      created_at: message.created_at
    }
  end

  def serialize_message_compact(message)
    return nil unless message

    {
      id: message.id,
      content: message.content&.truncate(100),
      sender_id: message.sender_id,
      message_type: message.message_type,
      created_at: message.created_at
    }
  end

  def serialize_reactions(reactions)
    reactions.group_by(&:emoji).map do |emoji, rxns|
      { emoji: emoji, count: rxns.size, user_ids: rxns.map(&:user_id) }
    end
  end
end
