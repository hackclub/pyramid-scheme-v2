class AddCampaignToTicketTransactions < ActiveRecord::Migration[8.0]
  def change
    add_reference :ticket_transactions, :campaign, null: true, foreign_key: true
  end
end
