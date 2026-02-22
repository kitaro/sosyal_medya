class Category < ApplicationRecord
  belongs_to :user, optional: true

  has_many :posts, foreign_key: 'primary_category_id'
  has_many :post_categories, dependent: :destroy
  has_many :categorized_posts, through: :post_categories, source: :post

  validates :name, presence: true, length: { maximum: 50 },
                   uniqueness: { scope: :user_id, case_sensitive: false, message: "already exists" }
  validates :slug, presence: true, length: { maximum: 100 }, uniqueness: { case_sensitive: false }, format: { with: /\A[a-zA-Z0-9_-]+\z/, message: "only allows letters, numbers, hyphens, and underscores" }
  validates :description, length: { maximum: 500 }, allow_blank: true
  validates :color, format: { with: /\A#[0-9A-Fa-f]{6}\z/, message: "must be a valid hex color" }, allow_blank: true

  # System categories (user_id is NULL)
  scope :system, -> { where(user_id: nil) }

  # User categories
  scope :user_created, -> { where.not(user_id: nil) }
  scope :public_categories, -> { where(is_public: true) }
  scope :private_categories, -> { where(is_public: false) }

  scope :system_default, -> { where(user_id: nil).order(created_at: :asc) }

  before_validation :generate_slug, if: -> { slug.blank? }
  before_destroy :reassign_posts_to_default

  def system_category?
    user_id.nil?
  end

  def user_category?
    !system_category?
  end

  # locale'e göre çevrilmiş isim (fallback: name sütunu)
  def translated_name(locale = I18n.locale)
    name_translations&.dig(locale.to_s) || name
  end

  # locale'e göre çevrilmiş açıklama (fallback: description sütunu)
  def translated_description(locale = I18n.locale)
    description_translations&.dig(locale.to_s) || description
  end

  def self.find_by_slug_or_id!(param)
    if param.to_s.match?(/\A\d+\z/)
      find(param)
    else
      where("LOWER(slug) = LOWER(?)", param).first!
    end
  end

  private

  def reassign_posts_to_default
    return if posts.empty?

    default = Category.system_default.where.not(id: id).first ||
              Category.create!(name: "Genel", is_public: true)

    posts.update_all(primary_category_id: default.id)
    Category.reset_counters(default.id, :posts)
  end

  def generate_slug
    length = 8
    10.times do
      self.slug = SecureRandom.alphanumeric(length)
      return unless Category.where("LOWER(slug) = LOWER(?)", slug).where.not(id: id).exists?
    end
    self.slug = SecureRandom.alphanumeric(length + 4)
  end
end
