class ConvertAllModelsToNanoid < ActiveRecord::Migration[8.0]
  def up
    # Drop all foreign key constraints first
    drop_all_foreign_keys
    
    # Convert all tables to use nanoid primary keys
    convert_table_to_nanoid('users')
    convert_table_to_nanoid('campaigns') 
    convert_table_to_nanoid('poster_templates')
    convert_table_to_nanoid('posters')
    convert_table_to_nanoid('prizes')
    convert_table_to_nanoid('ticket_transactions')
    convert_visits_to_nanoid
    
    # Update foreign key columns to nanoid format (but don't recreate constraints yet)
    update_foreign_key_columns
    
    puts "Nanoid conversion completed. Foreign key relationships will need to be rebuilt."
    puts "Note: All existing data relationships have been lost due to ID changes."
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Cannot reverse nanoid conversion"
  end

  private

  def drop_all_foreign_keys
    # Get all foreign key constraints
    fk_info = execute(<<~SQL)
      SELECT tc.constraint_name, tc.table_name, kcu.column_name
      FROM information_schema.table_constraints AS tc
      JOIN information_schema.key_column_usage AS kcu
        ON tc.constraint_name = kcu.constraint_name
        AND tc.table_schema = kcu.table_schema
      WHERE tc.constraint_type = 'FOREIGN KEY'
        AND tc.table_schema = current_schema()
    SQL
    
    fk_info.each do |row|
      table_name = row['table_name']
      constraint_name = row['constraint_name']
      puts "Dropping foreign key constraint #{constraint_name} from #{table_name}"
      execute "ALTER TABLE #{table_name} DROP CONSTRAINT IF EXISTS #{constraint_name};"
    end
  end

  def convert_table_to_nanoid(table_name)
    puts "Converting #{table_name} to nanoid..."
    
    # Create new table with nanoid primary key
    execute <<-SQL
      CREATE TABLE #{table_name}_new (LIKE #{table_name} INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
      ALTER TABLE #{table_name}_new DROP CONSTRAINT #{table_name}_new_pkey;
      ALTER TABLE #{table_name}_new ALTER COLUMN id TYPE char(8);
      ALTER TABLE #{table_name}_new ALTER COLUMN id SET DEFAULT nanoid_short();
      ALTER TABLE #{table_name}_new ADD PRIMARY KEY (id);
    SQL
    
    # Copy data but skip the ID column, let it get generated with nanoid
    columns = connection.columns(table_name).map(&:name).reject { |col| col == 'id' }
    columns_list = columns.join(', ')
    
    execute <<-SQL
      INSERT INTO #{table_name}_new (#{columns_list}) 
      SELECT #{columns_list} FROM #{table_name};
    SQL
    
    # Drop old table and rename new one
    execute "DROP TABLE #{table_name} CASCADE;"
    execute "ALTER TABLE #{table_name}_new RENAME TO #{table_name};"
    
    puts "Converted #{table_name} to nanoid"
  end

  def convert_visits_to_nanoid
    puts "Converting visits to nanoid..."
    
    execute <<-SQL
      CREATE TABLE visits_new (LIKE visits INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
      ALTER TABLE visits_new DROP CONSTRAINT visits_new_pkey;
      ALTER TABLE visits_new ALTER COLUMN id TYPE char(8);
      ALTER TABLE visits_new ALTER COLUMN id SET DEFAULT nanoid_short();
      ALTER TABLE visits_new ADD PRIMARY KEY (id);
    SQL
    
    # Copy data but skip the ID column, let it get generated with nanoid
    columns = connection.columns('visits').map(&:name).reject { |col| col == 'id' }
    columns_list = columns.join(', ')
    
    execute <<-SQL
      INSERT INTO visits_new (#{columns_list}) 
      SELECT #{columns_list} FROM visits;
    SQL
    
    # Drop old table and rename new one
    execute "DROP TABLE visits CASCADE;"
    execute "ALTER TABLE visits_new RENAME TO visits;"
    
    puts "Converted visits to nanoid"
  end
  
  def update_foreign_key_columns
    # Update all foreign key columns to be char(8) to match nanoid format
    foreign_key_columns = [
      ['posters', 'user_id'],
      ['posters', 'campaign_id'],
      ['posters', 'poster_template_id'],
      ['ticket_transactions', 'user_id'],
      ['ticket_transactions', 'approved_by_id'],
      ['ticket_transactions', 'campaign_id'],
      ['poster_templates', 'campaign_id'],
      ['prizes', 'campaign_id'],
      ['visits', 'campaign_id']
    ]
    
    foreign_key_columns.each do |table, column|
      begin
        execute "ALTER TABLE #{table} ALTER COLUMN #{column} TYPE char(8);"
        puts "Updated #{table}.#{column} to char(8)"
      rescue => e
        puts "Could not update #{table}.#{column}: #{e.message}"
      end
    end
  end
end
