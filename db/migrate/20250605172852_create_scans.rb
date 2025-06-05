class CreateScans < ActiveRecord::Migration[8.0]
  def change
    create_table :scans do |t|
      t.string :referral_code, null: false
      t.string :ip_address, null: false
      t.text :user_agent

      t.timestamps
    end
    
    add_index :scans, :referral_code
    add_index :scans, :created_at
  end
end
