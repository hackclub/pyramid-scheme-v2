class AddQrCodeUrlToPosters < ActiveRecord::Migration[8.0]
  def change
    add_column :posters, :qr_code_url, :string
  end
end
