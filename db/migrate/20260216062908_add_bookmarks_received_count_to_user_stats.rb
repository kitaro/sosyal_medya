class AddBookmarksReceivedCountToUserStats < ActiveRecord::Migration[8.1]
  def change
    add_column :user_stats, :bookmarks_received_count, :integer, default: 0, null: false
  end
end
