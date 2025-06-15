class WarehouseRecord < ApplicationRecord
  self.abstract_class = true
  
  # Prevent any write operations
  def readonly?
    true
  end
  
  # Class-level readonly enforcement
  def self.readonly?
    true
  end
  
  # Establish warehouse connection if available
  def self.establish_warehouse_connection
    return unless ENV["WAREHOUSE_DB_URL"].present?
    
    establish_connection(ENV["WAREHOUSE_DB_URL"])
  end
end
