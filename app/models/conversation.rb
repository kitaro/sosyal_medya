class Conversation < ApplicationRecord
  belongs_to :created_by, class_name: 'User'

  has_many :conversation_participants, dependent: :destroy
  has_many :participants, through: :conversation_participants, source: :user
  has_many :messages, dependent: :destroy

  # Kullanıcının aktif konuşmaları
  scope :for_user, ->(user) {
    joins(:conversation_participants)
      .where(conversation_participants: { user_id: user.id, left_at: nil })
  }

  scope :ordered, -> { order(Arel.sql('COALESCE(conversations.last_message_at, conversations.created_at) DESC')) }

  def other_participants(user)
    participants.where.not(id: user.id)
  end

  def unread_count_for(user)
    cp = conversation_participants.find { |p| p.user_id == user.id }
    return 0 unless cp

    last_read = cp.last_read_at || Time.at(0)
    messages.where('messages.created_at > ?', last_read).where.not(sender_id: user.id).count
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
