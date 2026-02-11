class AddMetadataToUserTokens < ActiveRecord::Migration[8.1]
  def change
    add_column :user_tokens, :metadata, :json
  end
end
