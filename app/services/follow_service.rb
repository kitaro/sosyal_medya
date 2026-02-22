class FollowService
  Result = Struct.new(:success?, :followship, :error, keyword_init: true)

  def self.follow(follower:, followed:)
    return Result.new(success?: false, error: 'Cannot follow yourself') if follower == followed

    followship = nil
    ActiveRecord::Base.transaction do
      status = followed.private_account? ? 'pending' : 'accepted'

      followship = follower.followships_as_follower.create!(
        followed: followed,
        status: status
      )
    end

    # Bildirim transaction dışında — deadlock riski ortadan kalkar
    notification_type = followship.pending? ? 'follow_request' : 'follow'
    NotifyJob.perform_later(
      recipient_id: followed.id, actor_id: follower.id,
      notifiable_type: 'Followship', notifiable_id: followship.id,
      type: notification_type
    )

    Result.new(success?: true, followship: followship)
  rescue ActiveRecord::RecordInvalid => e
    Result.new(success?: false, error: e.record.errors.full_messages.join(', '))
  end

  def self.unfollow(follower:, followed:)
    followship = follower.followships_as_follower.find_by!(followed: followed)
    followship.destroy!
    Result.new(success?: true, followship: followship)
  end

  def self.accept(followship:, current_user:)
    followship.accept!

    # Bildirim transaction dışında
    NotifyJob.perform_later(
      recipient_id: followship.follower_id, actor_id: current_user.id,
      notifiable_type: 'Followship', notifiable_id: followship.id,
      type: 'follow_accepted'
    )

    Result.new(success?: true, followship: followship)
  rescue ActiveRecord::RecordInvalid => e
    Result.new(success?: false, error: e.record.errors.full_messages.join(', '))
  end

  def self.reject(followship:)
    followship.reject!
    Result.new(success?: true, followship: followship)
  end
end
