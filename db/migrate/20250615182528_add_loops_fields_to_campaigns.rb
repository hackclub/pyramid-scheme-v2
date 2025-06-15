class AddLoopsFieldsToCampaigns < ActiveRecord::Migration[8.0]
  def change
    add_column :campaigns, :loops_ref_code_field, :string
    add_column :campaigns, :loops_qualified_signup_field, :string
  end
end
