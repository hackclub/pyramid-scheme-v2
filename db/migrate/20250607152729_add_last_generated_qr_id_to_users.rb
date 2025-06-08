class AddLastGeneratedQrIdToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :last_generated_qr_id, :string
  end
end
