class ConversationParticipant < ApplicationRecord
  belongs_to :conversation
  belongs_to :user

  validates :user_id, uniqueness: { scope: :conversation_id }

  scope :active, -> { where(left_at: nil) }
  scope :accepted, -> { where.not(accepted_at: nil) }
  scope :pending, -> { where(accepted_at: nil) }

  def mark_as_read!
    update!(last_read_at: Time.current)
  end

  def accept!
    update!(accepted_at: Time.current)
  end

  def left?
    left_at.present?
  end

  def pending?
    accepted_at.nil?
  end
end
