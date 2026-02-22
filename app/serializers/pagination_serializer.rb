module PaginationSerializer
  private

  # Kaminari collection için
  def pagination_meta(collection)
    {
      current_page: collection.current_page,
      total_pages: collection.total_pages,
      total_count: collection.total_count
    }
  end

  # Raw SQL pagination için
  def raw_pagination_meta(page, per_page, total_count)
    total_pages = [1, (total_count.to_f / per_page).ceil].max
    {
      current_page: page,
      total_pages: total_pages,
      total_count: total_count,
      per_page: per_page
    }
  end

  # Feed pagination — COUNT sorgusu olmadan, has_next_page flag'i ile
  def feed_pagination_meta(page, per_page, has_next_page)
    {
      current_page: page,
      total_pages: has_next_page ? page + 1 : page,
      total_count: nil,
      per_page: per_page
    }
  end
end
