class AddCompositePerformanceIndexes < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    # Feed: user_id + visibility + created_at
    add_index :posts, [:user_id, :visibility, :created_at],
              name: 'idx_posts_user_vis_created', order: { created_at: :desc },
              algorithm: :concurrently, if_not_exists: true

    # Reposts: user + tarih (feed UNION)
    add_index :reposts, [:user_id, :created_at],
              name: 'idx_reposts_user_created', order: { created_at: :desc },
              algorithm: :concurrently, if_not_exists: true

    # Comments: post + tarih (listeleme)
    add_index :comments, [:post_id, :created_at],
              name: 'idx_comments_post_created', order: { created_at: :desc },
              algorithm: :concurrently, if_not_exists: true

    # Notifications: recipient + read + tarih
    add_index :notifications, [:recipient_id, :read_at, :created_at],
              name: 'idx_notifications_recipient_read_created', order: { created_at: :desc },
              algorithm: :concurrently, if_not_exists: true

    # Conversation participants: user → conversation lookup
    add_index :conversation_participants, [:user_id, :conversation_id],
              name: 'idx_conv_part_user_conv',
              algorithm: :concurrently, if_not_exists: true

    # Followships: follower + status (feed sorgusu)
    add_index :followships, [:follower_id, :status],
              name: 'idx_followships_follower_status',
              algorithm: :concurrently, if_not_exists: true
  end
end
