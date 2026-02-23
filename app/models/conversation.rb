class Conversation < ApplicationRecord
  belongs_to :created_by, class_name: 'User'

  validates :group_name, length: { maximum: 100 }, allow_nil: true

  has_many :conversation_participants, dependent: :destroy
  has_many :participants, through: :conversation_participants, source: :user
  has_many :active_participants, -> { where(conversation_participants: { left_at: nil }) },
           through: :conversation_participants, source: :user
  has_many :messages, dependent: :destroy

  # Kullanıcının aktif konuşmaları
  scope :for_user, ->(user) {
    joins(:conversation_participants)
      .where(conversation_participants: { user_id: user.id, left_at: nil })
  }

  # Kabul edilmiş konuşmalar (inbox)
  scope :inbox_for_user, ->(user) {
    joins(:conversation_participants)
      .where(conversation_participants: { user_id: user.id, left_at: nil })
      .where.not(conversation_participants: { accepted_at: nil })
  }

  # Bekleyen mesaj istekleri
  scope :requests_for_user, ->(user) {
    joins(:conversation_participants)
      .where(conversation_participants: { user_id: user.id, left_at: nil, accepted_at: nil })
      .where(is_group: false)
  }

  scope :ordered, -> { order(Arel.sql('COALESCE(conversations.last_message_at, conversations.created_at) DESC')) }

  def other_participants(user)
    participants.where.not(id: user.id)
  end

  def display_name(current_user)
    return group_name if is_group && group_name.present?

    other = other_participants(current_user)
    other.map(&:username).join(', ')
  end

  # 1-1 konuşmada aynı iki kullanıcı arasında tekrar oluşturmayı engelle
  def self.find_direct_between(user_ids)
    return nil unless user_ids.size == 2

    where(is_group: false)
      .joins(:conversation_participants)
      .where(conversation_participants: { user_id: user_ids, left_at: nil })
      .group('conversations.id')
      .having('COUNT(conversation_participants.id) = 2')
      .first
  end
end
