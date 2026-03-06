# This migration comes from nexus_entities (originally 20260306000002)
class CreateNexusEntitiesEntityMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :nexus_entities_entity_memberships do |t|
      t.references :entity, null: false, foreign_key: { to_table: :nexus_entities_entities }
      t.references :user, null: false, foreign_key: { to_table: :users }
      t.string  :role
      t.date    :started_at
      t.date    :ended_at
      t.string  :visibility, null: false, default: "public"
      t.jsonb   :metadata, default: {}, null: false
      t.timestamps

      t.index [:entity_id, :user_id], unique: true, name: "idx_entity_memberships_unique"
    end
  end
end
