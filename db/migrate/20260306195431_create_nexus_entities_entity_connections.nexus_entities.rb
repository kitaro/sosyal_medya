# This migration comes from nexus_entities (originally 20260306000003)
class CreateNexusEntitiesEntityConnections < ActiveRecord::Migration[8.1]
  def change
    create_table :nexus_entities_entity_connections do |t|
      t.references :source_entity, null: false, foreign_key: { to_table: :nexus_entities_entities }
      t.references :target_entity, null: false, foreign_key: { to_table: :nexus_entities_entities }
      t.string  :connection_type, null: false
      t.jsonb   :metadata, default: {}, null: false
      t.timestamps

      t.index [:source_entity_id, :target_entity_id, :connection_type],
              unique: true, name: "idx_entity_connections_unique"
    end
  end
end
