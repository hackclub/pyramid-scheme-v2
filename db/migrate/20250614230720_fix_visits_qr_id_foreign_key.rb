class FixVisitsQrIdForeignKey < ActiveRecord::Migration[8.0]
  def up
    # First, remove the existing foreign key constraint
    remove_foreign_key :visits, :posters, column: :qr_id, name: :fk_rails_6d03e25969
    
    # Change the visits.qr_id column from bigint to string to match posters.qr_id
    change_column :visits, :qr_id, :string
    
    # Fix duplicate qr_id values before adding unique constraint
    execute <<-SQL
      UPDATE posters SET qr_id = CONCAT(qr_id, '_', id) 
      WHERE qr_id IN (
        SELECT qr_id FROM (
          SELECT qr_id FROM posters 
          WHERE qr_id IS NOT NULL 
          GROUP BY qr_id 
          HAVING COUNT(*) > 1
        ) AS duplicates
      );
    SQL
    
    # Add unique constraint to posters.qr_id so it can be referenced by foreign key
    add_index :posters, :qr_id, unique: true
    
    # Add the new foreign key constraint pointing to posters.qr_id
    add_foreign_key :visits, :posters, column: :qr_id, primary_key: :qr_id
  end

  def down
    # Remove the new foreign key constraint
    remove_foreign_key :visits, :posters, column: :qr_id
    
    # Remove the unique constraint from posters.qr_id
    remove_index :posters, :qr_id
    
    # Change the visits.qr_id column back to bigint
    change_column :visits, :qr_id, :bigint
    
    # Re-add the old foreign key constraint (pointing to posters.id)
    add_foreign_key :visits, :posters, column: :qr_id, name: :fk_rails_6d03e25969
  end
end
