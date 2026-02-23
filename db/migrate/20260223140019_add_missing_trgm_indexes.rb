class AddMissingTrgmIndexes < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    enable_extension 'pg_trgm'

    # Önceki migration'da oluşturulamamış trigram indeksler
    add_index :users, :username, using: :gin, opclass: :gin_trgm_ops,
              name: 'index_users_on_username_trgm', algorithm: :concurrently
    add_index :posts, :content, using: :gin, opclass: :gin_trgm_ops,
              name: 'index_posts_on_content_trgm', algorithm: :concurrently
    add_index :categories, :name, using: :gin, opclass: :gin_trgm_ops,
              name: 'index_categories_on_name_trgm', algorithm: :concurrently

    # Yeni — admin email araması ve hashtag araması için
    add_index :users, :email, using: :gin, opclass: :gin_trgm_ops,
              name: 'index_users_on_email_trgm', algorithm: :concurrently
    add_index :hashtags, :name, using: :gin, opclass: :gin_trgm_ops,
              name: 'index_hashtags_on_name_trgm', algorithm: :concurrently
  end
end
