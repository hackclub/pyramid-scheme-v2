class InstallNanoidFunctions < ActiveRecord::Migration[8.0]
  def up
    # Load and execute the nanoid SQL functions
    sql = File.read(Rails.root.join('db', 'nanoid.sql'))
    execute(sql)
  end

  def down
    execute("DROP FUNCTION IF EXISTS nanoid_short(int, text);")
    execute("DROP FUNCTION IF EXISTS nanoid_optimized_short(int, text, int, int);")
  end
end
