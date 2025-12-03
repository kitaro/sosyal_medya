class CreateUserLoginLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :user_login_logs do |t|
      t.references :user, null: false, foreign_key: true
      t.string :ip_address
      t.text :user_agent
      t.string :device_type
      t.string :browser
      t.string :os
      t.string :country
      t.string :city
      t.boolean :login_successful, default: true
      t.string :failure_reason
      t.integer :session_duration
      t.datetime :logged_out_at

      t.timestamps
    end
    add_index :user_login_logs, :created_at
    add_index :user_login_logs, :ip_address
    add_index :user_login_logs, :login_successful
  end
end
