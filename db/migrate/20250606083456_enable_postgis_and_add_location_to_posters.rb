class EnablePostgisAndAddLocationToPosters < ActiveRecord::Migration[8.0]
  def change
    # Enable PostGIS extension
    enable_extension "postgis"
    
    # Add a PostGIS point column for location (SRID 4326 is WGS84 lat/lng)
    execute <<-SQL
      ALTER TABLE posters ADD COLUMN location GEOMETRY(POINT,4326);
    SQL
    
    # Add spatial index for performance
    add_index :posters, :location, using: :gist
    
    # Update existing records to populate the new location column
    reversible do |dir|
      dir.up do
        execute <<-SQL
          UPDATE posters 
          SET location = ST_SetSRID(ST_MakePoint(longitude, latitude), 4326)
          WHERE latitude IS NOT NULL AND longitude IS NOT NULL;
        SQL
      end
    end
  end
end
