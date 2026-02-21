class AddAllowDmsFromToUserPreferences < ActiveRecord::Migration[8.1]
  def change
    add_column :user_preferences, :allow_dms_from, :string, default: 'everyone', null: false
  end
end
