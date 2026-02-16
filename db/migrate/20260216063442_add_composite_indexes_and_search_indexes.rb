class AddCompositeIndexesAndSearchIndexes < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    # Comments: kullanıcının son yorumları
    add_index :comments, [:user_id, :created_at], order: { created_at: :desc },
              name: 'index_comments_on_user_id_and_created_at', if_not_exists: true, algorithm: :concurrently

    # Comments: post'un son yorumları
    add_index :comments, [:post_id, :created_at], order: { created_at: :desc },
              name: 'index_comments_on_post_id_and_created_at', if_not_exists: true, algorithm: :concurrently

    # Bookmarks: kullanıcının son bookmark'ları
    add_index :bookmarks, [:user_id, :created_at], order: { created_at: :desc },
              name: 'index_bookmarks_on_user_id_and_created_at', if_not_exists: true, algorithm: :concurrently

    # User login logs: kullanıcının son giriş geçmişi
    add_index :user_login_logs, [:user_id, :created_at], order: { created_at: :desc },
              name: 'index_user_login_logs_on_user_id_and_created_at', if_not_exists: true, algorithm: :concurrently

    # Trigram index'ler — ILIKE aramaları için
    enable_extension 'pg_trgm'

    add_index :users, :username, using: :gin, opclass: :gin_trgm_ops,
              name: 'index_users_on_username_trgm', if_not_exists: true, algorithm: :concurrently

    add_index :posts, :content, using: :gin, opclass: :gin_trgm_ops,
              name: 'index_posts_on_content_trgm', if_not_exists: true, algorithm: :concurrently

    add_index :categories, :name, using: :gin, opclass: :gin_trgm_ops,
              name: 'index_categories_on_name_trgm', if_not_exists: true, algorithm: :concurrently
  end
end
