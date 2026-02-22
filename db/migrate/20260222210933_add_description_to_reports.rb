class AddDescriptionToReports < ActiveRecord::Migration[8.1]
  def change
    add_column :reports, :description, :text
  end
end
