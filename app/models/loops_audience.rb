class LoopsAudience < WarehouseRecord
  self.table_name = "base_loops.audience"
  
  # Class method to get available column names for admin dropdowns
  def self.available_field_names
    return [] unless ENV["WAREHOUSE_DB_URL"].present?
    
    begin
      establish_warehouse_connection
      # Use raw SQL to get column names since ActiveRecord may not properly handle schema-qualified tables
      result = connection.execute("SELECT column_name FROM information_schema.columns WHERE table_schema = 'base_loops' AND table_name = 'audience' ORDER BY ordinal_position")
      result.map { |row| row['column_name'] }
    rescue => e
      Rails.logger.error "Failed to fetch LoopsAudience column names: #{e.message}"
      []
    end
  end
  
  # Find records by a specific field value (e.g., ref code)  
  def self.find_by_field(field_name, value)
    return none unless ENV["WAREHOUSE_DB_URL"].present?
    
    begin
      establish_warehouse_connection
      where("#{connection.quote_column_name(field_name)} = ?", value)
    rescue => e
      Rails.logger.error "Failed to query LoopsAudience: #{e.message}"
      none
    end
  end
end
