class EnsureVisitsQrIdIsText < ActiveRecord::Migration[8.0]
  def up
    # Remove any foreign key constraints on qr_id if they exist
    begin
      remove_foreign_key :visits, :posters, column: :qr_id, name: :fk_rails_6d03e25969
    rescue ActiveRecord::StatementInvalid, ArgumentError
      # Ignore if foreign key doesn't exist
    end
    
    # Check if we have poster_id column (from rollback) and rename it to qr_id
    if column_exists?(:visits, :poster_id) && !column_exists?(:visits, :qr_id)
      rename_column :visits, :poster_id, :qr_id
    end
    
    # Ensure qr_id is text/string type, not bigint
    if column_exists?(:visits, :qr_id)
      change_column :visits, :qr_id, :string
    else
      add_column :visits, :qr_id, :string
    end
  end

  def down
    # Convert qr_id back to bigint if needed for rollback compatibility
    change_column :visits, :qr_id, :bigint if column_exists?(:visits, :qr_id)
  end
end
