class AddDeletedAtToMessages < ActiveRecord::Migration[8.1]
  def change
    add_column :messages, :deleted_at, :datetime
    add_index :messages, :deleted_at, where: "deleted_at IS NOT NULL"
  end
end
