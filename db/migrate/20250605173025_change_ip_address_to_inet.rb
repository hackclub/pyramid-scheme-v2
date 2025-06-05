class ChangeIpAddressToInet < ActiveRecord::Migration[8.0]
  def up
    change_column :scans, :ip_address, :inet, using: 'ip_address::inet'
  end
  
  def down
    change_column :scans, :ip_address, :string
  end
end
