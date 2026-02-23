module HashtagSerializer
  private

  def serialize_hashtag(hashtag)
    {
      id: hashtag.id,
      name: hashtag.name,
      posts_count: hashtag.posts_count
    }
  end
end
