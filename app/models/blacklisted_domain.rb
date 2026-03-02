class BlacklistedDomain < ApplicationRecord
  belongs_to :admin_user, class_name: 'User'

  validates :domain, presence: true, uniqueness: true

  def self.blocked?(url)
    domain = extract_domain(url)
    return false if domain.blank?

    exists?(domain: domain)
  end

  def self.extract_domain(url)
    URI.parse(url).host&.sub(/\Awww\./, '')
  rescue URI::InvalidURIError
    nil
  end
end
