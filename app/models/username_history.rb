class UsernameHistory < ApplicationRecord
  belongs_to :user

  validates :old_username, presence: true
  validates :new_username, presence: true
  validates :changed_at, presence: true
  validates :reserved_until, presence: true

  scope :active_reservations, -> { where('reserved_until > ?', Time.current) }
  scope :recent_first, -> { order(changed_at: :desc) }

  def self.username_reserved?(username)
    active_reservations
      .where('LOWER(old_username) = LOWER(?)', username)
      .exists?
  end

  def self.reserved_by_user?(username, user_id)
    active_reservations
      .where('LOWER(old_username) = LOWER(?)', username)
      .where(user_id: user_id)
      .exists?
  end

  def self.last_change_for_user(user_id)
    where(user_id: user_id).recent_first.first
  end
end
