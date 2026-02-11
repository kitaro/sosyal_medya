module CategorySerializer
  private

  # Full category: {id, name, slug, color, icon, posts_count, system_category} + optional detailed
  def serialize_category(category, detailed: false)
    data = {
      id: category.id,
      name: category.name,
      slug: category.slug,
      color: category.color,
      icon: category.icon,
      posts_count: category.posts_count,
      system_category: category.system_category?
    }

    data[:is_public] = category.is_public if category.user_category?

    if detailed
      data[:description] = category.description
      if category.user_category?
        data[:creator] = {
          id: category.user&.id,
          username: category.user&.username
        }
      end
    end

    data
  end

  # Compact for embedding in posts: {id, name, slug, color}
  def serialize_category_compact(category)
    {
      id: category.id,
      name: category.name,
      slug: category.slug,
      color: category.color
    }
  end
end
