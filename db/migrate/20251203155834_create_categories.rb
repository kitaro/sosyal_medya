class CreateCategories < ActiveRecord::Migration[8.1]
  def change
    create_table :categories do |t|
      t.references :user, null: true, foreign_key: true
      t.string :name, null: false
      t.string :slug, null: false
      t.text :description
      t.string :icon
      t.string :color
      t.boolean :is_public, default: true
      t.integer :posts_count, default: 0, null: false

      t.timestamps
    end
    add_index :categories, :slug
    add_index :categories, [:name, :user_id], unique: true, where: "user_id IS NOT NULL"
    add_index :categories, :name, unique: true, where: "user_id IS NULL"
  end
end
