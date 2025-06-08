class AddCampaignToPrizes < ActiveRecord::Migration[8.0]
  def change
    add_reference :prizes, :campaign, null: true, foreign_key: true
    add_column :prizes, :campaign_exclusive, :boolean, default: false
  end
end
