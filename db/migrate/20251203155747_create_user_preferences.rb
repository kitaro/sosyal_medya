class CreateUserPreferences < ActiveRecord::Migration[8.1]
  def change
    create_table :user_preferences do |t|
      t.references :user, null: false, foreign_key: true
      t.string :timezone, default: 'UTC'
      t.string :locale, default: 'en'
      t.string :theme, default: 'light'
      t.boolean :email_notifications, default: true
      t.boolean :push_notifications, default: true
      t.boolean :sms_notifications, default: false
      t.boolean :show_online_status, default: true
      t.boolean :allow_tagging, default: true
      t.string :profile_visibility, default: 'public'
      t.json :notification_settings
      t.json :privacy_settings

      t.timestamps
    end
  end
end
