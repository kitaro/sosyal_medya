class UserToken < ApplicationRecord
  belongs_to :user

  validates :token, presence: true, uniqueness: true
  validates :token_type, presence: true, inclusion: { in: %w[email_verification password_reset email_change 2fa_backup] }

  scope :active, -> { where('expires_at > ? AND used_at IS NULL', Time.current) }
  scope :expired, -> { where('expires_at <= ?', Time.current) }
  scope :unused, -> { where(used_at: nil) }
  scope :used, -> { where.not(used_at: nil) }

  # Check if token is valid
  def valid_token?
    !expired? && !used?
  end

  def expired?
    expires_at.present? && expires_at < Time.current
  end

  def used?
    used_at.present?
  end

  def mark_as_used!(ip_address, country = nil)
    update!(
      used_at: Time.current,
      used_ip_address: ip_address,
      used_country: country
    )
  end

  def suspicious_usage?
    return false if used_ip_address.blank? || created_ip_address.blank?
    created_ip_address != used_ip_address
  end

  def different_country?
    return false if used_country.blank? || created_country.blank?
    created_country != used_country
  end

  # Generate secure token
  def self.generate_token
    SecureRandom.urlsafe_base64(32)
  end

  # Hash token for storage
  def self.hash_token(token)
    Digest::SHA256.hexdigest(token)
  end

  # Create email verification token for a user (returns [record, raw_token])
  def self.create_email_verification!(user, ip_address:, country: nil)
    raw_token = generate_token
    record = create!(
      user: user,
      token: hash_token(raw_token),
      token_type: 'email_verification',
      expires_at: 24.hours.from_now,
      created_ip_address: ip_address,
      created_country: country
    )
    [record, raw_token]
  end

  # Create email change token (returns [record, raw_token])
  def self.create_email_change!(user, new_email:, ip_address:, country: nil)
    raw_token = generate_token
    record = create!(
      user: user,
      token: hash_token(raw_token),
      token_type: 'email_change',
      expires_at: 24.hours.from_now,
      created_ip_address: ip_address,
      created_country: country,
      metadata: { pending_email: new_email }
    )
    [record, raw_token]
  end

  # Create password reset token (returns [record, raw_token])
  def self.create_password_reset!(user, ip_address:, country: nil)
    raw_token = generate_token
    record = create!(
      user: user,
      token: hash_token(raw_token),
      token_type: 'password_reset',
      expires_at: 1.hour.from_now,
      created_ip_address: ip_address,
      created_country: country
    )
    [record, raw_token]
  end
end
