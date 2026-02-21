class AddTranslationsToCategories < ActiveRecord::Migration[8.1]
  def change
    add_column :categories, :name_translations, :jsonb, default: {}
    add_column :categories, :description_translations, :jsonb, default: {}
  end
end
