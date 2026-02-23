class AddPinnedAtToPosts < ActiveRecord::Migration[8.1]
  def change
    add_column :posts, :pinned_at, :datetime
    add_index :posts, [:user_id, :pinned_at], where: "pinned_at IS NOT NULL", name: "index_posts_on_user_pinned"
  end
end
