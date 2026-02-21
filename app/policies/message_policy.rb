class MessagePolicy < ApplicationPolicy
  def create_reaction?
    record.conversation.conversation_participants.exists?(user_id: user.id, left_at: nil)
  end

  def destroy_reaction?
    record.conversation.conversation_participants.exists?(user_id: user.id, left_at: nil)
  end
end
