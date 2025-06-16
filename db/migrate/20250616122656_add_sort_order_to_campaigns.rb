class AddSortOrderToCampaigns < ActiveRecord::Migration[8.0]
  def change
    add_column :campaigns, :sort_order, :integer, default: 0, null: false
    add_index :campaigns, :sort_order
    
    # Set initial sort_order values based on current alphabetical order
    reversible do |dir|
      dir.up do
        Campaign.order(:name).each_with_index do |campaign, index|
          campaign.update_column(:sort_order, index)
        end
      end
    end
  end
end
