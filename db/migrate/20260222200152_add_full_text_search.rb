class AddFullTextSearch < ActiveRecord::Migration[8.1]
  def up
    # Posts: tsvector sütunu + GIN index + trigger
    add_column :posts, :search_vector, :tsvector

    execute "UPDATE posts SET search_vector = to_tsvector('simple', coalesce(content, ''))"

    add_index :posts, :search_vector, using: :gin, name: 'idx_posts_search_vector'

    execute <<~SQL
      CREATE TRIGGER posts_search_vector_update
      BEFORE INSERT OR UPDATE OF content ON posts
      FOR EACH ROW EXECUTE FUNCTION
      tsvector_update_trigger(search_vector, 'pg_catalog.simple', content)
    SQL

    # Users: expression GIN index (stored sütun yerine)
    execute <<~SQL
      CREATE INDEX idx_users_search_username
      ON users USING gin(to_tsvector('simple', coalesce(username, '')))
    SQL

    # Profiles: expression GIN index
    execute <<~SQL
      CREATE INDEX idx_profiles_search_fullname
      ON user_profiles USING gin(to_tsvector('simple', coalesce(full_name, '')))
    SQL
  end

  def down
    execute "DROP TRIGGER IF EXISTS posts_search_vector_update ON posts"
    remove_index :posts, name: 'idx_posts_search_vector', if_exists: true
    remove_column :posts, :search_vector

    execute "DROP INDEX IF EXISTS idx_users_search_username"
    execute "DROP INDEX IF EXISTS idx_profiles_search_fullname"
  end
end
