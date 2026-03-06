module NexusEntities
  class EntityMembership < ApplicationRecord
    VISIBILITIES = %w[public selected private].freeze

    belongs_to :entity, class_name: "NexusEntities::Entity", counter_cache: :members_count
    belongs_to :user, class_name: "::User"

    validates :user_id, uniqueness: { scope: :entity_id, message: "is already a member" }
    validates :visibility, inclusion: { in: VISIBILITIES }
    validates :role, length: { maximum: 50 }, allow_blank: true

    scope :active, -> { where(ended_at: nil).or(where(ended_at: Date.current..)) }
    scope :visible_to_public, -> { where(visibility: "public") }
  end
end
