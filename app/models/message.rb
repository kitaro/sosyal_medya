class Message < ApplicationRecord
  belongs_to :conversation
  belongs_to :sender, class_name: 'User'

  has_many :message_images, dependent: :destroy
  has_many :message_reactions, dependent: :destroy

  validates :content, presence: true, if: -> { message_type == 'text' }
  validates :content, length: { maximum: 5000 }, allow_blank: true
  validates :message_type, inclusion: { in: %w[text image system] }
  validate :sender_must_be_participant

  scope :recent, -> { order(created_at: :desc) }

  after_create :touch_conversation

  def soft_delete!
    transaction do
      update_columns(content: nil, deleted_at: Time.current)
      message_images.destroy_all
      message_reactions.destroy_all
    end
  end

  def deleted?
    deleted_at.present?
  end

  private

  def sender_must_be_participant
    return unless conversation && sender_id
    unless conversation.conversation_participants.where(user_id: sender_id, left_at: nil).exists?
      errors.add(:sender, "must be an active participant of the conversation")
    end
  end

  def touch_conversation
    conversation.update_column(:last_message_at, created_at)
  end
end
