class AddPosterTutorialCompletedToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :poster_tutorial_completed, :boolean, default: false, null: false
  end
end
