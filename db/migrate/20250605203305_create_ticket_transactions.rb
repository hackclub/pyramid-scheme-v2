class CreateTicketTransactions < ActiveRecord::Migration[8.0]
  def change
    create_table :ticket_transactions do |t|
      t.references :user, null: false, foreign_key: true
      t.decimal :amount
      t.text :description
      t.string :status
      t.string :transaction_type
      t.references :approved_by, null: true, foreign_key: { to_table: :users }
      t.datetime :approved_at

      t.timestamps
    end
  end
end
