class AddRemovedAtToPostMedia < ActiveRecord::Migration[8.1]
  def change
    add_column :post_media, :removed_at, :datetime
    add_index :post_media, :removed_at, where: "removed_at IS NOT NULL"
  end
end
