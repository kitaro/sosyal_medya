class Category < ApplicationRecord
  belongs_to :user, optional: true

  has_many :posts, foreign_key: 'primary_category_id'
  has_many :post_categories, dependent: :destroy

  validates :name, presence: true, length: { maximum: 50 }
  validates :slug, presence: true, length: { maximum: 100 }, format: { with: /\A[a-z0-9_-]+\z/, message: "only allows lowercase letters, numbers, hyphens, and underscores" }
  validates :color, format: { with: /\A#[0-9A-Fa-f]{6}\z/, message: "must be a valid hex color" }, allow_blank: true

  # System categories (user_id is NULL)
  scope :system, -> { where(user_id: nil) }

  # User categories
  scope :user_created, -> { where.not(user_id: nil) }
  scope :public_categories, -> { where(is_public: true) }
  scope :private_categories, -> { where(is_public: false) }

  scope :system_default, -> { where(user_id: nil).order(created_at: :asc) }

  before_validation :generate_slug, if: -> { slug.blank? }

  def system_category?
    user_id.nil?
  end

  def user_category?
    !system_category?
  end

  private

  def generate_slug
    self.slug = name.to_s.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/(^-|-$)/, '')
  end
end
