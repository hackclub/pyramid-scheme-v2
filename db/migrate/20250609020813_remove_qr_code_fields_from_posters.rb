class RemoveQrCodeFieldsFromPosters < ActiveRecord::Migration[8.0]
  def change
    remove_column :posters, :qr_code_detected, :boolean
    remove_column :posters, :qr_code_data, :text
  end
end
