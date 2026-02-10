class UserProfile < ApplicationRecord
  belongs_to :user

  validates :full_name, length: { maximum: 100 }, allow_blank: true
  validates :bio, length: { maximum: 500 }, allow_blank: true
  validates :motto, length: { maximum: 160 }, allow_blank: true
  validates :city, length: { maximum: 100 }, allow_blank: true
  validates :country, length: { is: 2 }, allow_blank: true
  validates :website, length: { maximum: 500 }, format: { with: URI::DEFAULT_PARSER.make_regexp(%w[http https]), message: "must be a valid URL" }, allow_blank: true
end
