class AddUniqueIndexToCategoriesSlug < ActiveRecord::Migration[8.1]
  def change
    add_index :categories, :slug, unique: true
  end
end
