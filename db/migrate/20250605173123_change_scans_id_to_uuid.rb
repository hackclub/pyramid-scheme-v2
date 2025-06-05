class ChangeScansIdToUuid < ActiveRecord::Migration[8.0]
  def change
    # This is complex to do safely with existing data
    # Let's create a new table instead and copy data
    create_table :new_scans, id: false do |t|
      t.string :id, limit: 12, null: false, primary_key: true
      t.string :referral_code, null: false
      t.inet :ip_address, null: false
      t.text :user_agent
      t.timestamps
    end
    
    add_index :new_scans, :id, unique: true
    add_index :new_scans, :referral_code
    add_index :new_scans, :created_at
    
    # Copy existing data (if any) with new IDs
    # We'll handle ID generation in Rails since gen_random_bytes might not be available
    Scan.reset_column_information
    connection.execute("SELECT * FROM scans").each do |row|
      # Generate a simple 12-character random ID
      new_id = 12.times.map { ('a'..'z').to_a.sample }.join
      connection.execute("
        INSERT INTO new_scans (id, referral_code, ip_address, user_agent, created_at, updated_at)
        VALUES ('#{new_id}', '#{row['referral_code']}', '#{row['ip_address']}', 
                '#{connection.quote_string(row['user_agent'])}', '#{row['created_at']}', '#{row['updated_at']}')
      ")
    end
    
    drop_table :scans
    rename_table :new_scans, :scans
  end
end
