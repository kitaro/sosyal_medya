class CreateUsernameHistories < ActiveRecord::Migration[8.1]
  def change
    create_table :username_histories do |t|
      # Kullanici adi degisiklik gecmisi
      t.references :user, null: false, foreign_key: true
      t.string :old_username, null: false
      t.string :new_username, null: false
      t.datetime :changed_at, null: false, default: -> { 'CURRENT_TIMESTAMP' }
      t.datetime :reserved_until, null: false
      t.string :changed_ip_address

      t.timestamps
    end

    add_index :username_histories, :old_username,
              name: :index_username_histories_on_old_username

    add_index :username_histories, [:old_username, :reserved_until],
              name: :index_username_histories_on_reservation

    add_index :username_histories, [:user_id, :changed_at],
              name: :index_username_histories_on_user_history
  end
end
