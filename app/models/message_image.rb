class MessageImage < ApplicationRecord
  belongs_to :message

  validates :image_url, presence: true
  validate :image_url_must_be_internal

  after_destroy :purge_blob

  private

  def image_url_must_be_internal
    return if image_url.blank?

    uri = URI.parse(image_url)
    unless uri.path&.start_with?('/rails/active_storage/')
      errors.add(:image_url, 'must be an internal URL')
    end
  rescue URI::InvalidURIError
    errors.add(:image_url, 'is not a valid URL')
  end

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
