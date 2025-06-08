class RemoveDescriptionFromCampaigns < ActiveRecord::Migration[8.0]
  def change
    remove_column :campaigns, :description, :text
  end
end
