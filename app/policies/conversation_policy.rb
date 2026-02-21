class ConversationPolicy < ApplicationPolicy
  def show?
    participant?
  end

  def destroy?
    participant?
  end

  def read?
    participant?
  end

  private

  def participant?
    record.conversation_participants.exists?(user_id: user.id, left_at: nil)
  end
end
