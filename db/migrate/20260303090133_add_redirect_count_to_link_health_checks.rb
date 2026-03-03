class AddRedirectCountToLinkHealthChecks < ActiveRecord::Migration[8.1]
  def change
    add_column :link_health_checks, :redirect_count, :integer, default: 0, null: false
  end
end
