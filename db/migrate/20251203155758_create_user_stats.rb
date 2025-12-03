class CreateUserStats < ActiveRecord::Migration[8.1]
  def change
    create_table :user_stats do |t|
      t.references :user, null: false, foreign_key: true
      t.integer :followers_count, default: 0, null: false
      t.integer :following_count, default: 0, null: false
      t.integer :posts_count, default: 0, null: false
      t.integer :likes_received_count, default: 0, null: false
      t.integer :comments_received_count, default: 0, null: false
      t.integer :reposts_received_count, default: 0, null: false
      t.integer :sign_in_count, default: 0, null: false
      t.datetime :last_sign_in_at
      t.string :last_sign_in_ip
      t.datetime :last_activity_at

      t.timestamps
    end
    add_index :user_stats, :followers_count
    add_index :user_stats, :posts_count
  end
end
