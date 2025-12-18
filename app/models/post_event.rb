class PostEvent < ApplicationRecord
  enum event_type: {
    view: 0,
    like: 1,
    bookmark: 2,
    repost: 3,
    comment: 4
  }

  validates :event_type, presence: true
end
