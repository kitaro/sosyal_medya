class PostMedium < ApplicationRecord
  belongs_to :post

  validates :media_type, presence: true, inclusion: { in: %w[video link poll document] }
  validates :position, numericality: { greater_than_or_equal_to: 0 }

  default_scope { order(position: :asc) }

  # Scopes
  scope :videos, -> { where(media_type: 'video') }
  scope :links, -> { where(media_type: 'link', removed_at: nil) }
  scope :links_with_removed, -> { where(media_type: 'link') }
  scope :polls, -> { where(media_type: 'poll') }
  scope :documents, -> { where(media_type: 'document') }
  scope :suspicious, -> { where(flagged_suspicious: true) }

  def video?
    media_type == 'video'
  end

  def link?
    media_type == 'link'
  end

  def poll?
    media_type == 'poll'
  end

  def document?
    media_type == 'document'
  end

  def removed?
    removed_at.present?
  end

  def suspicious?
    flagged_suspicious?
  end
end
