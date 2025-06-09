class AddQrCodeFieldsToPosters < ActiveRecord::Migration[8.0]
  def change
    add_column :posters, :qr_code_detected, :boolean
    add_column :posters, :qr_code_data, :text
  end
end
