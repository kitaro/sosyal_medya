# This migration comes from nexus_entities (originally 20260306000001)
class CreateNexusEntitiesEntities < ActiveRecord::Migration[8.1]
  def change
    create_table :nexus_entities_entities do |t|
      t.string   :entity_type, null: false
      t.string   :name, null: false
      t.string   :slug, null: false
      t.text     :description
      t.string   :avatar_url
      t.string   :cover_url
      t.string   :visibility, null: false, default: "public"
      t.references :owner, null: false, foreign_key: { to_table: :users }
      t.boolean  :verified, default: false, null: false
      t.jsonb    :metadata, default: {}, null: false
      t.datetime :starts_at
      t.datetime :ends_at
      t.string   :website
      t.string   :location
      t.integer  :members_count, default: 0, null: false
      t.integer  :followers_count, default: 0, null: false
      t.timestamps

      t.index :slug, unique: true
      t.index :entity_type
      t.index :visibility
      t.index "to_tsvector('simple', coalesce(name, ''))", using: :gin, name: "idx_entities_search_name"
    end
  end
end
