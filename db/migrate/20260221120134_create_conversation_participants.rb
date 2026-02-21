class CreateConversationParticipants < ActiveRecord::Migration[8.1]
  def change
    create_table :conversation_participants do |t|
      t.references :conversation, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.datetime :last_read_at
      t.boolean :muted, default: false, null: false
      t.datetime :left_at

      t.timestamps
    end

    add_index :conversation_participants, [:conversation_id, :user_id], unique: true, name: 'idx_conv_participants_unique'
    add_index :conversation_participants, [:user_id, :left_at], name: 'idx_conv_participants_active'
  end
end
