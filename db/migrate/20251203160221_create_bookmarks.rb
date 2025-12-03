class CreateBookmarks < ActiveRecord::Migration[8.1]
  def change
    create_table :bookmarks do |t|
      t.references :user, null: false, foreign_key: true
      t.references :post, null: false, foreign_key: true
      t.string :collection_name
      t.text :notes

      t.timestamps
    end
    add_index :bookmarks, :collection_name
    add_index :bookmarks, [:user_id, :post_id, :collection_name], unique: true, name: 'index_bookmarks_on_user_post_collection'
    add_index :bookmarks, :created_at
  end
end
