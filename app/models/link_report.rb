class LinkReport < ApplicationRecord
  belongs_to :reporter, class_name: 'User'
  belongs_to :resolved_by, class_name: 'User', optional: true

  REASONS = %w[phishing malware scam spam inappropriate other].freeze
  STATUSES = %w[pending resolved dismissed].freeze

  validates :url, :domain, presence: true
  validates :reason, inclusion: { in: REASONS }
  validates :status, inclusion: { in: STATUSES }
  validates :reporter_id, uniqueness: { scope: :url, message: 'already reported this link' }

  scope :pending, -> { where(status: 'pending') }
  scope :resolved, -> { where(status: 'resolved') }
  scope :dismissed, -> { where(status: 'dismissed') }

  before_validation :extract_domain, on: :create

  private

  def extract_domain
    self.domain = BlacklistedDomain.extract_domain(url) if url.present? && domain.blank?
  end
end
