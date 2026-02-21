class Message < ApplicationRecord
  belongs_to :conversation
  belongs_to :sender, class_name: 'User'

  has_many :message_images, dependent: :destroy
  has_many :message_reactions, dependent: :destroy

  validates :content, presence: true, if: -> { message_type == 'text' }
  validates :content, length: { maximum: 5000 }, allow_nil: true
  validates :message_type, inclusion: { in: %w[text image system] }

  scope :recent, -> { order(created_at: :desc) }

  after_create :touch_conversation

  private

  def touch_conversation
    conversation.update_column(:last_message_at, created_at)
  end
end
