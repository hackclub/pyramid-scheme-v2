class AddCampaignToVisits < ActiveRecord::Migration[8.0]
  def change
    add_reference :visits, :campaign, null: true, foreign_key: true
  end
end
