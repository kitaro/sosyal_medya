class CreateLinkReports < ActiveRecord::Migration[8.1]
  def change
    create_table :link_reports do |t|
      t.references :reporter, null: false, foreign_key: { to_table: :users }
      t.string     :url,      null: false
      t.string     :domain,   null: false
      t.string     :reason,   null: false
      t.text       :description
      t.string     :status,   null: false, default: 'pending'
      t.references :resolved_by, foreign_key: { to_table: :users }, null: true
      t.datetime   :resolved_at
      t.timestamps
    end

    add_index :link_reports, [:reporter_id, :url], unique: true, name: 'idx_link_reports_unique_user_url'
    add_index :link_reports, :domain
    add_index :link_reports, :status
  end
end
