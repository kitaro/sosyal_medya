module UserSerializer
  private

  # Embedded in posts/comments: {id, username, avatar_url}
  def serialize_user_mini(user)
    {
      id: user.id,
      username: user.username,
      avatar_url: user.profile.avatar_url
    }
  end

  # Search/listing: {id, username, full_name, avatar_url, bio, followers_count}
  def serialize_user_card(user)
    {
      id: user.id,
      username: user.username,
      full_name: user.profile.full_name,
      avatar_url: user.profile.avatar_url,
      bio: user.profile.bio,
      followers_count: user.stat&.followers_count || 0
    }
  end

  # Full profile: {id, username, email, full_name, bio, motto, avatar_url, created_at}
  def serialize_user_full(user)
    {
      id: user.id,
      username: user.username,
      email: user.email,
      full_name: user.profile.full_name,
      bio: user.profile.bio,
      motto: user.profile.motto,
      avatar_url: user.profile.avatar_url,
      created_at: user.created_at
    }
  end
end
