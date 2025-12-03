class CreateReposts < ActiveRecord::Migration[8.1]
  def change
    create_table :reposts do |t|
      t.references :user, null: false, foreign_key: true
      t.bigint :original_post_id, null: false
      t.text :comment

      t.timestamps
    end
    add_foreign_key :reposts, :posts, column: :original_post_id
    add_index :reposts, :original_post_id
    add_index :reposts, :created_at
    add_index :reposts, [:user_id, :original_post_id, :comment], unique: true, name: 'index_reposts_on_user_post_comment'
  end
end
