class CreateLinkHealthChecks < ActiveRecord::Migration[8.1]
  def change
    create_table :link_health_checks do |t|
      t.string :url, null: false
      t.integer :status_code
      t.boolean :healthy, default: true, null: false
      t.string :error_message
      t.integer :check_count, default: 0, null: false
      t.datetime :last_checked_at, null: false
      t.timestamps
    end

    add_index :link_health_checks, :url, unique: true
    add_index :link_health_checks, [:healthy, :last_checked_at]
  end
end
