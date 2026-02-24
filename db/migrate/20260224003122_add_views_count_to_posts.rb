class AddViewsCountToPosts < ActiveRecord::Migration[8.1]
  def change
    add_column :posts, :views_count, :integer, default: 0, null: false

    reversible do |dir|
      dir.up do
        execute <<~SQL
          UPDATE posts SET views_count = sub.cnt
          FROM (
            SELECT post_id, COUNT(DISTINCT user_id) AS cnt
            FROM post_events WHERE event_type = 0
            GROUP BY post_id
          ) sub
          WHERE posts.id = sub.post_id
        SQL
      end
    end
  end
end
