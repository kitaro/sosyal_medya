class CreatePostEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :post_events do |t|
      t.references :user, null: false
      t.references :post, null: false

      # enum: view, like, bookmark, repost, comment
      t.integer :event_type, null: false

      t.integer :duration_ms
      t.datetime :created_at, null: false
    end

    # hızlı discover sorguları için
    add_index :post_events, [:post_id, :event_type]

    # zaman bazlı analizler
    add_index :post_events, :created_at

    # spam / dedup (24h filtre DB tarafında yapılacak)
    add_index :post_events,
      [:user_id, :post_id, :event_type, :created_at],
      name: "index_post_events_dedup"
  end
end
