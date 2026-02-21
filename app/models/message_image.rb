class MessageImage < ApplicationRecord
  belongs_to :message

  validates :image_url, presence: true
  validate :image_url_must_be_internal

  private

  def image_url_must_be_internal
    return if image_url.blank?

    uri = URI.parse(image_url)
    return if uri.path&.start_with?('/rails/active_storage/')
  rescue URI::InvalidURIError
    errors.add(:image_url, 'is not a valid URL')
  end
end
