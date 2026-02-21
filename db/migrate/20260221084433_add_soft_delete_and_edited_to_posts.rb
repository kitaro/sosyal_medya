class AddSoftDeleteAndEditedToPosts < ActiveRecord::Migration[8.1]
  def change
    add_column :posts, :deleted_at, :datetime
    add_column :posts, :is_edited, :boolean, default: false, null: false

    add_index :posts, :deleted_at, where: "deleted_at IS NOT NULL"
    add_index :posts, [:user_id, :deleted_at], name: "index_posts_on_user_id_and_deleted_at"
  end
end
