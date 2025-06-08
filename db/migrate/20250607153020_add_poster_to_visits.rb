class AddPosterToVisits < ActiveRecord::Migration[8.0]
  def change
    add_reference :visits, :poster, null: true, foreign_key: true
  end
end
