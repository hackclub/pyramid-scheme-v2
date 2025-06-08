class RemoveDescriptionFromPosters < ActiveRecord::Migration[8.0]
  def change
    remove_column :posters, :description, :text
  end
end
