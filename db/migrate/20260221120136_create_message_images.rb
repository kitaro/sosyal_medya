class CreateMessageImages < ActiveRecord::Migration[8.1]
  def change
    create_table :message_images do |t|
      t.references :message, null: false, foreign_key: true
      t.string :image_url, null: false
      t.integer :position, default: 0, null: false

      t.timestamps
    end
  end
end
