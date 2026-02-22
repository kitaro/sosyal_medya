class CreateUserWarnings < ActiveRecord::Migration[8.1]
  def change
    create_table :user_warnings do |t|
      t.references :user, null: false, foreign_key: true
      t.references :warned_by, null: false, foreign_key: { to_table: :users }
      t.string :reason, null: false
      t.text :description
      t.references :reportable, polymorphic: true, null: true
      t.timestamps
    end

    add_index :user_warnings, [:user_id, :created_at]
    add_column :users, :warnings_count, :integer, default: 0, null: false
  end
end
