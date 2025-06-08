class RemoveDescriptionAndEmojiFromCampaigns < ActiveRecord::Migration[8.0]
  def change
    remove_column :campaigns, :description, :text
    remove_column :campaigns, :emoji, :string
  end
end
