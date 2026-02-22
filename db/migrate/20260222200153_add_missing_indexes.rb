class AddMissingIndexes < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    # reports.resolved_by_id — foreign key var ama index yok
    add_index :reports, :resolved_by_id,
              name: 'idx_reports_resolved_by',
              algorithm: :concurrently, if_not_exists: true

    # bookmarks(user_id, created_at) — sıralı listeleme için
    add_index :bookmarks, [:user_id, :created_at],
              name: 'idx_bookmarks_user_created',
              order: { created_at: :desc },
              algorithm: :concurrently, if_not_exists: true

    # conversations(is_group) — find_direct_between sorgusu için
    add_index :conversations, :is_group,
              name: 'idx_conversations_is_group',
              algorithm: :concurrently, if_not_exists: true
  end
end
