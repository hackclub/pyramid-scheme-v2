class RenamePosterIdToQrIdInVisits < ActiveRecord::Migration[8.0]
  def change
    rename_column :visits, :poster_id, :qr_id
  end
end
