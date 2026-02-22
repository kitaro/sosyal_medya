class Report < ApplicationRecord
  belongs_to :reporter, class_name: 'User'
  belongs_to :reportable, polymorphic: true
  belongs_to :resolved_by, class_name: 'User', optional: true

  REASONS = %w[spam sexual hate_speech harassment violence misinformation other].freeze
  STATUSES = %w[pending resolved dismissed].freeze

  validates :reason, inclusion: { in: REASONS }
  validates :status, inclusion: { in: STATUSES }
  validates :reporter_id, uniqueness: { scope: [:reportable_type, :reportable_id], message: 'already reported this content' }

  scope :pending, -> { where(status: 'pending') }
  scope :resolved, -> { where(status: 'resolved') }
  scope :dismissed, -> { where(status: 'dismissed') }
  scope :recent, -> { order(created_at: :desc) }
end
