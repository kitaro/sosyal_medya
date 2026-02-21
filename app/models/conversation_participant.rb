class ConversationParticipant < ApplicationRecord
  belongs_to :conversation
  belongs_to :user

  scope :active, -> { where(left_at: nil) }

  def mark_as_read!
    update!(last_read_at: Time.current)
  end

  def left?
    left_at.present?
  end
end
