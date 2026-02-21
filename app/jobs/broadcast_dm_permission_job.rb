class BroadcastDmPermissionJob < ApplicationJob
  queue_as :default

  def perform(user_id)
    user = User.find_by(id: user_id)
    return unless user

    setting = user.preference&.allow_dms_from || 'everyone'

    # Tüm 1-1 konuşmaları katılımcılarıyla birlikte tek sorguda yükle
    direct_conversations = Conversation.for_user(user)
                                        .where(is_group: false)
                                        .includes(conversation_participants: :user)
                                        .to_a

    partners = direct_conversations.filter_map do |conv|
      cp = conv.conversation_participants.detect { |p| p.user_id != user.id && p.left_at.nil? }
      cp ? [conv, cp.user] : nil
    end

    # 'following' ayarıysa takip durumunu topluca çek
    following_set = if setting == 'following'
      user.following.where(id: partners.map { |_, u| u.id }).pluck(:id).to_set
    else
      Set.new
    end

    partners.each do |conv, other|
      reply_allowed = case setting
                      when 'everyone' then true
                      when 'following' then following_set.include?(other.id)
                      when 'nobody' then false
                      else true
                      end

      UserNotificationChannel.broadcast_to(other, {
        type: 'dm_permission_changed',
        conversation_id: conv.id,
        can_reply: reply_allowed
      })
    end
  end
end
