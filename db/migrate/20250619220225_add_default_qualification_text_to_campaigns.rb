class AddDefaultQualificationTextToCampaigns < ActiveRecord::Migration[8.0]
  def change
    add_column :campaigns, :default_qualification_text, :string
  end
end
