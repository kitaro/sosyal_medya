class CreateContentModerations < ActiveRecord::Migration[8.1]
  def change
    create_table :content_moderations do |t|
      t.references :post, null: false, foreign_key: true
      t.string :status, null: false, default: 'pending'
      t.string :flagged_by
      t.string :rejection_reason
      t.jsonb :details, default: {}
      t.timestamps
    end

    add_index :content_moderations, :status
    add_index :content_moderations, [:post_id, :status]
  end
end
