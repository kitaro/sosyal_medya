class PostImage < ApplicationRecord
  belongs_to :post

  validates :image_url, presence: true, format: { with: URI::DEFAULT_PARSER.make_regexp(%w[http https]) }
  validates :position, numericality: { greater_than_or_equal_to: 0 }

  default_scope { order(position: :asc) }

  after_destroy :purge_blob

  private

  def purge_blob
    return if image_url.blank?

    signed_id = image_url[%r{/rails/active_storage/blobs/(?:redirect/)?(.+?)/}, 1]
    return unless signed_id

    blob = ActiveStorage::Blob.find_signed(signed_id)
    blob&.purge_later
  rescue ActiveSupport::MessageVerifier::InvalidSignature, ActiveRecord::RecordNotFound
    # Blob already gone or invalid URL — nothing to clean up
  end
end
