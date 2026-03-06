module NexusEntities
  class EntityConnection < ApplicationRecord
    CONNECTION_TYPES = %w[located_at part_of sponsored_by partnered_with organized_by].freeze

    belongs_to :source_entity, class_name: "NexusEntities::Entity"
    belongs_to :target_entity, class_name: "NexusEntities::Entity"

    validates :connection_type, presence: true, inclusion: { in: CONNECTION_TYPES }
    validates :source_entity_id, uniqueness: {
      scope: [:target_entity_id, :connection_type],
      message: "connection already exists"
    }
    validate :not_self_referencing

    private

    def not_self_referencing
      errors.add(:target_entity_id, "cannot connect to itself") if source_entity_id == target_entity_id
    end
  end
end
