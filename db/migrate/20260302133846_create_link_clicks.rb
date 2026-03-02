class CreateLinkClicks < ActiveRecord::Migration[8.1]
  def change
    create_table :link_clicks do |t|
      t.references :user, null: false
      t.references :post, null: false
      t.string :url, null: false
      t.datetime :created_at, null: false
    end

    add_index :link_clicks, [:url, :created_at]
    add_index :link_clicks, [:user_id, :post_id, :url, :created_at], name: "index_link_clicks_dedup"
  end
end
