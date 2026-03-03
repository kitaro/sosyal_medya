class AddSuspiciousFieldsToPostMedia < ActiveRecord::Migration[8.1]
  def change
    add_column :post_media, :flagged_suspicious, :boolean, default: false, null: false
    add_column :post_media, :suspicious_reasons, :jsonb, default: []
    add_index :post_media, :flagged_suspicious, where: "flagged_suspicious = true"
  end
end
