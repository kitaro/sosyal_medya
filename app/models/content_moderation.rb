class ContentModeration < ApplicationRecord
  belongs_to :post, -> { unscope(where: :deleted_at) }

  validates :status, inclusion: { in: %w[pending approved rejected] }

  scope :pending, -> { where(status: 'pending') }
  scope :rejected, -> { where(status: 'rejected') }
  scope :recent, -> { order(created_at: :desc) }
end
