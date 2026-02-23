class AddAcceptedAtToConversationParticipants < ActiveRecord::Migration[8.1]
  def up
    add_column :conversation_participants, :accepted_at, :datetime

    # Mevcut tüm katılımcıları accepted olarak işaretle
    execute "UPDATE conversation_participants SET accepted_at = created_at"

    add_index :conversation_participants, [:user_id, :accepted_at, :left_at],
              name: 'idx_conv_part_user_accepted_left'
  end

  def down
    remove_index :conversation_participants, name: 'idx_conv_part_user_accepted_left'
    remove_column :conversation_participants, :accepted_at
  end
end
