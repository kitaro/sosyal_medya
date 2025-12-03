class CreateFollowships < ActiveRecord::Migration[8.1]
  def change
    create_table :followships do |t|
      t.bigint :follower_id, null: false
      t.bigint :followed_id, null: false
      t.string :status, default: 'accepted', null: false

      t.timestamps
    end
    add_foreign_key :followships, :users, column: :follower_id
    add_foreign_key :followships, :users, column: :followed_id
    add_index :followships, :follower_id
    add_index :followships, :followed_id
    add_index :followships, :status
    add_index :followships, [:follower_id, :followed_id], unique: true
    add_index :followships, [:followed_id, :status]
  end
end
