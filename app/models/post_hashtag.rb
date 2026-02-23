class PostHashtag < ApplicationRecord
  belongs_to :post
  belongs_to :hashtag, counter_cache: :posts_count

  validates :post_id, uniqueness: { scope: :hashtag_id }
end
