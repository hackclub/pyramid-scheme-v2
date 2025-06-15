class ConvertReferredSignUpsToNanoid < ActiveRecord::Migration[8.0]
  def up
    # Drop existing foreign key constraints
    remove_foreign_key :referred_sign_ups, :campaigns, column: :campaign_id if foreign_key_exists?(:referred_sign_ups, :campaigns, column: :campaign_id)
    remove_foreign_key :referred_sign_ups, :users, column: :referrer_id if foreign_key_exists?(:referred_sign_ups, :users, column: :referrer_id)
    
    # Create new table with nanoid primary key
    create_table :referred_sign_ups_new, id: false do |t|
      t.column :id, 'character(8)', null: false, default: -> { 'nanoid_short()' }, primary_key: true
      t.string :email
      t.column :campaign_id, 'character(8)', null: false
      t.column :referrer_id, 'character(8)', null: false
      t.jsonb :loops_data
      t.datetime :signup_detected_at
      t.datetime :qualified_detected_at
      t.datetime :new_signup_notified_at
      t.datetime :qualified_signup_notified_at
      t.timestamps
    end
    
    # Copy data from old table to new table
    execute <<-SQL
      INSERT INTO referred_sign_ups_new (email, campaign_id, referrer_id, loops_data, signup_detected_at, qualified_detected_at, new_signup_notified_at, qualified_signup_notified_at, created_at, updated_at)
      SELECT email, campaign_id, referrer_id, loops_data, signup_detected_at, qualified_detected_at, new_signup_notified_at, qualified_signup_notified_at, created_at, updated_at
      FROM referred_sign_ups;
    SQL
    
    # Drop the old table and rename the new one
    drop_table :referred_sign_ups
    rename_table :referred_sign_ups_new, :referred_sign_ups
    
    # Add back foreign key constraints
    add_foreign_key :referred_sign_ups, :campaigns, column: :campaign_id
    add_foreign_key :referred_sign_ups, :users, column: :referrer_id
    
    # Add indexes
    add_index :referred_sign_ups, [:email, :campaign_id], unique: true
    add_index :referred_sign_ups, :campaign_id
    add_index :referred_sign_ups, :referrer_id
    add_index :referred_sign_ups, :signup_detected_at
    add_index :referred_sign_ups, :qualified_detected_at
  end
  
  def down
    raise ActiveRecord::IrreversibleMigration, "Cannot reverse nanoid conversion"
  end
end
