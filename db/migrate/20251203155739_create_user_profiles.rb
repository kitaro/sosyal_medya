class CreateUserProfiles < ActiveRecord::Migration[8.1]
  def change
    create_table :user_profiles do |t|
      t.references :user, null: false, foreign_key: true
      t.string :full_name
      t.text :bio
      t.string :avatar_url
      t.string :cover_photo_url
      t.string :website
      t.date :birth_date
      t.string :gender
      t.string :country
      t.string :city

      t.timestamps
    end
    add_index :user_profiles, :country
  end
end
