class AddIndexToScansForUniqueCount < ActiveRecord::Migration[8.0]
  def change
    # Add composite index for efficient unique count queries
    add_index :scans, [:ip_address, :user_agent], name: 'index_scans_on_ip_address_and_user_agent'
  end
end
