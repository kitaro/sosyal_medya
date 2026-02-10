class FixNullUniquenessForRepostsAndBookmarks < ActiveRecord::Migration[8.1]
  def change
    # Reposts: bir kullanici ayni postu sadece 1 kez repost edebilir
    # Eski index NULL comment ile calismiyordu (NULL != NULL in PostgreSQL)
    remove_index :reposts, name: :index_reposts_on_user_post_comment
    add_index :reposts, [:user_id, :original_post_id], unique: true, name: :index_reposts_on_user_id_and_original_post_id

    # Bookmarks: collection_name NULL oldugunda duplicate'leri engelle
    # Eski index NULL collection_name ile calismiyordu
    remove_index :bookmarks, name: :index_bookmarks_on_user_post_collection
    # collection_name IS NOT NULL icin: ayni koleksiyonda ayni postu 1 kez bookmark
    add_index :bookmarks, [:user_id, :post_id, :collection_name],
              unique: true,
              where: "collection_name IS NOT NULL",
              name: :index_bookmarks_on_user_post_collection_not_null
    # collection_name IS NULL icin: koleksiyonsuz ayni postu 1 kez bookmark
    add_index :bookmarks, [:user_id, :post_id],
              unique: true,
              where: "collection_name IS NULL",
              name: :index_bookmarks_on_user_post_null_collection
  end
end
