class AddPerformanceIndexes < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    # Feed/discover sorguları: visibility + created_at composite
    add_index :posts, [:visibility, :created_at], order: { created_at: :desc },
              name: 'index_posts_on_visibility_and_created_at', if_not_exists: true, algorithm: :concurrently

    # Case-insensitive username lookup
    add_index :users, 'LOWER(username)',
              name: 'index_users_on_lower_username', unique: true, if_not_exists: true, algorithm: :concurrently

    # Case-insensitive short_code lookup
    add_index :posts, 'LOWER(short_code)',
              name: 'index_posts_on_lower_short_code', unique: true, if_not_exists: true, algorithm: :concurrently

    # Case-insensitive category slug lookup
    add_index :categories, 'LOWER(slug)',
              name: 'index_categories_on_lower_slug', unique: true, if_not_exists: true, algorithm: :concurrently
  end
end
