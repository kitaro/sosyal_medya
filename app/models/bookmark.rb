class Bookmark < ApplicationRecord
  include UserStatCountable

  belongs_to :user
  belongs_to :post

  validates :collection_name, length: { maximum: 100 }, allow_nil: true
  validates :user_id, uniqueness: { scope: [:post_id, :collection_name], message: "already bookmarked in this collection", unless: -> { collection_name.nil? } }
  validates :user_id, uniqueness: { scope: :post_id, message: "already bookmarked", conditions: -> { where(collection_name: nil) }, if: -> { collection_name.nil? } }

  scope :in_collection, ->(name) { where(collection_name: name) }
  scope :without_collection, -> { where(collection_name: nil) }
  scope :recent, -> { order(created_at: :desc) }

  counts_user_stat :bookmarks_received_count

  def self.collections_for_user(user)
    where(user: user).where.not(collection_name: nil).distinct.pluck(:collection_name)
  end
end
