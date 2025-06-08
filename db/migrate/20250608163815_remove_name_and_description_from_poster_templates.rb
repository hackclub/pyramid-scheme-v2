class RemoveNameAndDescriptionFromPosterTemplates < ActiveRecord::Migration[8.0]
  def change
    remove_column :poster_templates, :name, :string
    remove_column :poster_templates, :description, :text
  end
end
