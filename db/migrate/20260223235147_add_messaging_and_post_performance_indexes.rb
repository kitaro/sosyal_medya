class AddMessagingAndPostPerformanceIndexes < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    # Conversation unread count sorgusu için composite index
    # conversations_controller#index: WHERE conversation_id IN (...) AND sender_id != X ORDER BY created_at
    add_index :messages, [:conversation_id, :sender_id, :created_at],
              name: "idx_messages_conv_sender_created",
              algorithm: :concurrently,
              if_not_exists: true

    # Posts: soft-deleted satırları hariç tutan partial index'ler
    # Mevcut indeksler deleted_at IS NULL filtresi içermiyor — tüm postlar taranıyor
    add_index :posts, [:visibility, :created_at],
              name: "idx_posts_visibility_created_active",
              where: "(deleted_at IS NULL)",
              order: { created_at: :desc },
              algorithm: :concurrently,
              if_not_exists: true

    add_index :posts, [:user_id, :visibility, :created_at],
              name: "idx_posts_user_vis_created_active",
              where: "(deleted_at IS NULL)",
              order: { created_at: :desc },
              algorithm: :concurrently,
              if_not_exists: true
  end
end
