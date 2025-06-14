class RenameEiPosterIdToQrIdOnPosters < ActiveRecord::Migration[8.0]
  def change
    rename_column :posters, :poster_id, :qr_id
  end
end
