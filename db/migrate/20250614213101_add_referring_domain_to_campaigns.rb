class AddReferringDomainToCampaigns < ActiveRecord::Migration[8.0]
  def change
    add_column :campaigns, :referring_domain, :string
    add_index :campaigns, :referring_domain, unique: true
  end
end
