module UserSerializer
  private

  # Embedded in posts/comments: {id, username, avatar_url}
  def serialize_user_mini(user)
    {
      id: user.id,
      username: user.username,
      avatar_url: user.profile&.avatar_url
    }
  end

  # Search/listing: {id, username, full_name, avatar_url, bio, followers_count, is_online}
  def serialize_user_card(user)
    show_online = user.preference&.show_online_status
    {
      id: user.id,
      username: user.username,
      full_name: user.profile&.full_name,
      avatar_url: user.profile&.avatar_url,
      bio: user.profile&.bio,
      followers_count: user.stat&.followers_count || 0,
      is_online: show_online ? user.last_seen_at.present? && user.last_seen_at > 5.minutes.ago : false
    }
  end

  # Full profile: {id, username, full_name, bio, motto, avatar_url, created_at, is_online, last_seen_at}
  # Email only included when include_email: true (own profile / admin)
  def serialize_user_full(user, include_email: false)
    show_online = user.preference&.show_online_status
    data = {
      id: user.id,
      username: user.username,
      full_name: user.profile&.full_name,
      bio: user.profile&.bio,
      motto: user.profile&.motto,
      avatar_url: user.profile&.avatar_url,
      created_at: user.created_at,
      is_online: show_online ? user.last_seen_at.present? && user.last_seen_at > 5.minutes.ago : false,
      last_seen_at: show_online ? user.last_seen_at : nil
    }
    data[:email] = user.email if include_email
    data
  end
end
