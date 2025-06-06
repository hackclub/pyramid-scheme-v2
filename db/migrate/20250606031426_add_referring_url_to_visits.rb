class AddReferringUrlToVisits < ActiveRecord::Migration[8.0]
  def change
    add_column :visits, :referring_url, :text
  end
end
