class CreatePostMedia < ActiveRecord::Migration[8.1]
  def change
    create_table :post_media do |t|
      t.references :post, null: false, foreign_key: true
      t.string :media_type, null: false
      t.string :media_url
      t.json :media_data
      t.integer :position, default: 0

      t.timestamps
    end
    add_index :post_media, :media_type
    add_index :post_media, :position
  end
end
