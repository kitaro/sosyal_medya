class CreateUserTokens < ActiveRecord::Migration[8.1]
  def change
    create_table :user_tokens do |t|
      t.references :user, null: false, foreign_key: true
      t.string :token, null: false
      t.string :token_type, null: false
      t.datetime :expires_at
      t.datetime :used_at
      t.string :created_ip_address
      t.string :created_country
      t.string :used_ip_address
      t.string :used_country

      t.timestamps
    end
    add_index :user_tokens, :token, unique: true
    add_index :user_tokens, :token_type
    add_index :user_tokens, :expires_at
    add_index :user_tokens, :used_at
    add_index :user_tokens, :created_ip_address
    add_index :user_tokens, :used_ip_address
  end
end
