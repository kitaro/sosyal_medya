module CategorySerializer
  private

  # Full category: {id, name, slug, color, icon, posts_count, system_category} + optional detailed
  def serialize_category(category, detailed: false)
    locale = I18n.locale.to_s

    data = {
      id: category.id,
      name: translated_category_name(category, locale),
      slug: category.slug,
      color: category.color,
      icon: category.icon,
      posts_count: category.posts_count,
      system_category: category.system_category?
    }

    data[:is_public] = category.is_public if category.user_category?

    if detailed
      data[:description] = translated_category_description(category, locale)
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
    locale = I18n.locale.to_s

    {
      id: category.id,
      name: translated_category_name(category, locale),
      slug: category.slug,
      color: category.color
    }
  end

  # Locale → EN fallback → name sütunu
  def translated_category_name(category, locale)
    category.name_translations&.dig(locale) ||
      category.name_translations&.dig('en') ||
      category.name
  end

  # Locale → EN fallback → description sütunu
  def translated_category_description(category, locale)
    category.description_translations&.dig(locale) ||
      category.description_translations&.dig('en') ||
      category.description
  end
end
