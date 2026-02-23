class MessagePolicy < ApplicationPolicy
  def destroy?
    record.sender_id == user.id
  end

  def create_reaction?
    record.conversation.conversation_participants.exists?(user_id: user.id, left_at: nil)
  end

  def destroy_reaction?
    record.conversation.conversation_participants.exists?(user_id: user.id, left_at: nil)
  end
end
