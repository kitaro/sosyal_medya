class LinkClick < ApplicationRecord
  belongs_to :user
  belongs_to :post

  validates :url, presence: true
end
