class AddMessagingSettingsToUserPreferences < ActiveRecord::Migration[8.1]
  def change
    add_column :user_preferences, :show_read_receipts, :boolean, default: true, null: false
    add_column :user_preferences, :show_typing_indicator, :boolean, default: true, null: false
  end
end
