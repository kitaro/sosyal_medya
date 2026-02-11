class AddShortCodeToPosts < ActiveRecord::Migration[8.0]
  def up
    add_column :posts, :short_code, :string, limit: 8

    Post.reset_column_information
    Post.where(short_code: nil).find_each do |post|
      post.update_column(:short_code, SecureRandom.alphanumeric(8))
    end

    change_column_null :posts, :short_code, false
    add_index :posts, :short_code, unique: true
  end

  def down
    remove_column :posts, :short_code
  end
end
