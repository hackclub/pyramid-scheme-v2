class UpdateActiveStorageForNanoidIds < ActiveRecord::Migration[8.0]
  def up
    # First, drop foreign key constraints that would prevent type changes
    remove_foreign_key :active_storage_attachments, :active_storage_blobs
    remove_foreign_key :active_storage_variant_records, :active_storage_blobs
    
    # Change record_id from bigint to string to support nanoid primary keys
    change_column :active_storage_attachments, :record_id, :string, null: false
    
    # Change the primary keys and foreign keys to string to be consistent
    change_column :active_storage_blobs, :id, :string, null: false
    change_column :active_storage_attachments, :id, :string, null: false
    change_column :active_storage_attachments, :blob_id, :string, null: false
    change_column :active_storage_variant_records, :id, :string, null: false
    change_column :active_storage_variant_records, :blob_id, :string, null: false
    
    # Re-add foreign key constraints
    add_foreign_key :active_storage_attachments, :active_storage_blobs, column: :blob_id
    add_foreign_key :active_storage_variant_records, :active_storage_blobs, column: :blob_id
  end
  
  def down
    # Drop foreign key constraints first
    remove_foreign_key :active_storage_attachments, :active_storage_blobs
    remove_foreign_key :active_storage_variant_records, :active_storage_blobs
    
    # Reverse the changes - convert back to bigint
    change_column :active_storage_attachments, :record_id, :bigint, null: false
    change_column :active_storage_blobs, :id, :bigint, null: false
    change_column :active_storage_attachments, :id, :bigint, null: false
    change_column :active_storage_attachments, :blob_id, :bigint, null: false
    change_column :active_storage_variant_records, :id, :bigint, null: false
    change_column :active_storage_variant_records, :blob_id, :bigint, null: false
    
    # Re-add foreign key constraints
    add_foreign_key :active_storage_attachments, :active_storage_blobs, column: :blob_id
    add_foreign_key :active_storage_variant_records, :active_storage_blobs, column: :blob_id
  end
end
