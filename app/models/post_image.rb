class PostImage < ApplicationRecord
  belongs_to :post

  validates :image_url, presence: true, format: { with: URI::DEFAULT_PARSER.make_regexp(%w[http https]) }
  validates :position, numericality: { greater_than_or_equal_to: 0 }

  default_scope { order(position: :asc) }
end
