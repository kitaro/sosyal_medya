class AddPartialIndexesForNotificationsAndTokens < ActiveRecord::Migration[8.1]
  def change
    # Okunmamis bildirimleri hizli sorgulamak icin
    add_index :notifications, [:recipient_id, :created_at],
              where: "read_at IS NULL",
              name: :index_notifications_unread

    # Kullanilmamis ve suresi dolmamis token'lari hizli bulmak icin
    add_index :user_tokens, [:user_id, :token_type],
              where: "used_at IS NULL",
              name: :index_user_tokens_active
  end
end
