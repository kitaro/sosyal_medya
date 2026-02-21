class CreateConversations < ActiveRecord::Migration[8.1]
  def change
    create_table :conversations do |t|
      t.boolean :is_group, default: false, null: false
      t.string :group_name
      t.references :created_by, null: false, foreign_key: { to_table: :users }
      t.datetime :last_message_at

      t.timestamps
    end

    add_index :conversations, :last_message_at, order: :desc
  end
end
