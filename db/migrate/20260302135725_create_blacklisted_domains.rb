class CreateBlacklistedDomains < ActiveRecord::Migration[8.1]
  def change
    create_table :blacklisted_domains do |t|
      t.string :domain, null: false
      t.string :reason
      t.references :admin_user, null: false, foreign_key: { to_table: :users }
      t.timestamps
    end

    add_index :blacklisted_domains, :domain, unique: true
  end
end
