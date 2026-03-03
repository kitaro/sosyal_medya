class LinkHealthCheck < ApplicationRecord
  validates :url, presence: true, uniqueness: true

  scope :broken, -> { where(healthy: false) }
  scope :healthy_links, -> { where(healthy: true) }
  scope :stale, -> { where('last_checked_at < ?', 24.hours.ago) }

  def self.needs_check?(url)
    record = find_by(url: url)
    record.nil? || record.last_checked_at < 24.hours.ago
  end
end
