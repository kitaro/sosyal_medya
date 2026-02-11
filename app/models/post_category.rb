class PostCategory < ApplicationRecord
  belongs_to :post
  belongs_to :category, counter_cache: :posts_count

  validates :post_id, uniqueness: { scope: :category_id, message: "already has this category" }
end
