class Hashtag < ApplicationRecord
  has_many :post_hashtags, dependent: :destroy
  has_many :posts, through: :post_hashtags

  validates :name, presence: true, uniqueness: true, length: { minimum: 1, maximum: 100 }

  before_validation :normalize_name

  HASHTAG_REGEX = /#([a-zA-Z0-9_\p{L}]+)/

  scope :trending, ->(limit: 10) {
    joins(:post_hashtags)
      .joins("INNER JOIN posts ON posts.id = post_hashtags.post_id")
      .where("posts.created_at > ?", 7.days.ago)
      .where(posts: { deleted_at: nil, visibility: 'public' })
      .where(posts: { user_id: User.where(account_status: 'active').select(:id) })
      .group("hashtags.id")
      .select("hashtags.*, COUNT(post_hashtags.id) AS recent_count")
      .order(Arel.sql("COUNT(post_hashtags.id) DESC"))
      .limit(limit)
  }

  def self.extract_names(text)
    return [] if text.blank?
    text.scan(HASHTAG_REGEX).flatten.map { |name| name.downcase(:turkic) }.uniq
  end

  def self.find_or_create_by_names(names)
    return [] if names.blank?
    normalized = names.map { |n| n.downcase(:turkic) }.uniq
    existing = where(name: normalized).index_by(&:name)
    normalized.map { |name| existing[name] || create!(name: name) }
  end

  private

  def normalize_name
    self.name = name&.downcase(:turkic)&.strip
  end
end
