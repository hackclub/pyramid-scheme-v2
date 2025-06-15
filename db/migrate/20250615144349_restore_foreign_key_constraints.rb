class RestoreForeignKeyConstraints < ActiveRecord::Migration[8.0]
  def up
    # Clean up orphaned foreign key references first
    cleanup_orphaned_references
    
    # Add foreign key constraints back with proper nanoid column types
    
    # Posters foreign keys
    add_foreign_key :posters, :users, column: :user_id, primary_key: :id
    add_foreign_key :posters, :campaigns, column: :campaign_id, primary_key: :id
    add_foreign_key :posters, :poster_templates, column: :poster_template_id, primary_key: :id
    
    # Ticket transactions foreign keys
    add_foreign_key :ticket_transactions, :users, column: :user_id, primary_key: :id
    add_foreign_key :ticket_transactions, :users, column: :approved_by_id, primary_key: :id
    add_foreign_key :ticket_transactions, :campaigns, column: :campaign_id, primary_key: :id
    
    # Poster templates foreign keys
    add_foreign_key :poster_templates, :campaigns, column: :campaign_id, primary_key: :id
    
    # Prizes foreign keys
    add_foreign_key :prizes, :campaigns, column: :campaign_id, primary_key: :id
    
    # Visits foreign keys (campaign only, referral_code is not a foreign key)
    add_foreign_key :visits, :campaigns, column: :campaign_id, primary_key: :id
    
    # Active Storage foreign keys (these use bigint ids, not nanoid)
    add_foreign_key :active_storage_attachments, :active_storage_blobs, column: :blob_id, primary_key: :id
    add_foreign_key :active_storage_variant_records, :active_storage_blobs, column: :blob_id, primary_key: :id
    
    puts "Foreign key constraints restored for all nanoid tables"
  end

  def down
    # Remove all foreign key constraints
    remove_foreign_key :posters, :users if foreign_key_exists?(:posters, :users)
    remove_foreign_key :posters, :campaigns if foreign_key_exists?(:posters, :campaigns)
    remove_foreign_key :posters, :poster_templates if foreign_key_exists?(:posters, :poster_templates)
    
    remove_foreign_key :ticket_transactions, column: :user_id if foreign_key_exists?(:ticket_transactions, column: :user_id)
    remove_foreign_key :ticket_transactions, column: :approved_by_id if foreign_key_exists?(:ticket_transactions, column: :approved_by_id)
    remove_foreign_key :ticket_transactions, :campaigns if foreign_key_exists?(:ticket_transactions, :campaigns)
    
    remove_foreign_key :poster_templates, :campaigns if foreign_key_exists?(:poster_templates, :campaigns)
    remove_foreign_key :prizes, :campaigns if foreign_key_exists?(:prizes, :campaigns)
    remove_foreign_key :visits, :campaigns if foreign_key_exists?(:visits, :campaigns)
    
    remove_foreign_key :active_storage_attachments, :active_storage_blobs if foreign_key_exists?(:active_storage_attachments, :active_storage_blobs)
    remove_foreign_key :active_storage_variant_records, :active_storage_blobs if foreign_key_exists?(:active_storage_variant_records, :active_storage_blobs)
  end

  private

  def cleanup_orphaned_references
    puts "Cleaning up orphaned foreign key references..."
    
    # Clean up posters with invalid foreign keys (delete orphaned records)
    orphaned_posters = execute("SELECT COUNT(*) FROM posters WHERE user_id NOT IN (SELECT id FROM users)").first['count']
    puts "Deleting #{orphaned_posters} orphaned posters..."
    execute "DELETE FROM posters WHERE user_id NOT IN (SELECT id FROM users)"
    
    execute "UPDATE posters SET campaign_id = NULL WHERE campaign_id IS NOT NULL AND campaign_id NOT IN (SELECT id FROM campaigns)"
    execute "UPDATE posters SET poster_template_id = NULL WHERE poster_template_id IS NOT NULL AND poster_template_id NOT IN (SELECT id FROM poster_templates)"
    
    # Clean up ticket_transactions with invalid foreign keys  
    execute "DELETE FROM ticket_transactions WHERE user_id NOT IN (SELECT id FROM users)"
    execute "UPDATE ticket_transactions SET approved_by_id = NULL WHERE approved_by_id IS NOT NULL AND approved_by_id NOT IN (SELECT id FROM users)"
    execute "UPDATE ticket_transactions SET campaign_id = NULL WHERE campaign_id IS NOT NULL AND campaign_id NOT IN (SELECT id FROM campaigns)"
    
    # Clean up poster_templates with invalid foreign keys
    execute "DELETE FROM poster_templates WHERE campaign_id NOT IN (SELECT id FROM campaigns)"
    
    # Clean up prizes with invalid foreign keys
    execute "UPDATE prizes SET campaign_id = NULL WHERE campaign_id IS NOT NULL AND campaign_id NOT IN (SELECT id FROM campaigns)"
    
    # Clean up visits with invalid foreign keys
    execute "UPDATE visits SET campaign_id = NULL WHERE campaign_id IS NOT NULL AND campaign_id NOT IN (SELECT id FROM campaigns)"
    
    puts "Cleanup completed"
  end
end
