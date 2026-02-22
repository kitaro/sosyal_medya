class CreateBlocks < ActiveRecord::Migration[8.1]
  def change
    create_table :blocks do |t|
      t.bigint :blocker_id, null: false
      t.bigint :blocked_id, null: false
      t.timestamps
    end

    add_foreign_key :blocks, :users, column: :blocker_id
    add_foreign_key :blocks, :users, column: :blocked_id
    add_index :blocks, [:blocker_id, :blocked_id], unique: true, name: 'idx_blocks_unique'
    add_index :blocks, :blocked_id, name: 'idx_blocks_blocked'
  end
end
