class UserLoginLog < ApplicationRecord
  belongs_to :user

  scope :successful, -> { where(login_successful: true) }
  scope :failed, -> { where(login_successful: false) }
  scope :recent, -> { order(created_at: :desc) }

  def duration_in_minutes
    return nil unless session_duration
    (session_duration / 60.0).round(2)
  end

  def still_active?
    logged_out_at.nil?
  end
end
