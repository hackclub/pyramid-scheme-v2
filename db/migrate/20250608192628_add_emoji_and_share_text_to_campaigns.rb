class AddEmojiAndShareTextToCampaigns < ActiveRecord::Migration[8.0]
  def change
    add_column :campaigns, :emoji, :string
    add_column :campaigns, :share_text, :text
  end
end
