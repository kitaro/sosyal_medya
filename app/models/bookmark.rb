class Bookmark < ApplicationRecord
  belongs_to :user
  belongs_to :post

  validates :user_id, uniqueness: { scope: [:post_id, :collection_name], message: "already bookmarked in this collection" }

  scope :in_collection, ->(name) { where(collection_name: name) }
  scope :without_collection, -> { where(collection_name: nil) }
  scope :recent, -> { order(created_at: :desc) }

  def self.collections_for_user(user)
    where(user: user).where.not(collection_name: nil).distinct.pluck(:collection_name)
  end
end
