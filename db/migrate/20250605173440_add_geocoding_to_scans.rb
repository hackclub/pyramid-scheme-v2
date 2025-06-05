class AddGeocodingToScans < ActiveRecord::Migration[8.0]
  def change
    add_column :scans, :latitude, :decimal, precision: 10, scale: 6
    add_column :scans, :longitude, :decimal, precision: 10, scale: 6
    add_column :scans, :city, :string
    add_column :scans, :region, :string
    add_column :scans, :country_name, :string
    add_column :scans, :country_code, :string, limit: 2
    add_column :scans, :postal_code, :string
    add_column :scans, :timezone, :string
    add_column :scans, :org, :string
    add_column :scans, :geocoded_at, :datetime
    
    add_index :scans, :country_code
    add_index :scans, :geocoded_at
  end
end
