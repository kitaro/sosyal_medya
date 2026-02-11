class ChangeShortCodeLimitOnPosts < ActiveRecord::Migration[8.1]
  def change
    change_column :posts, :short_code, :string, limit: 16, null: false
  end
end
