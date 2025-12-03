class CreatePosts < ActiveRecord::Migration[8.1]
  def change
    create_table :posts do |t|
      t.references :user, null: false, foreign_key: true
      t.references :primary_category, null: false, foreign_key: { to_table: :categories }
      t.text :content
      t.string :visibility, default: 'public', null: false
      t.integer :likes_count, default: 0, null: false
      t.integer :comments_count, default: 0, null: false
      t.integer :reposts_count, default: 0, null: false

      t.timestamps
    end
    add_index :posts, :visibility
    add_index :posts, :created_at
  end
end
