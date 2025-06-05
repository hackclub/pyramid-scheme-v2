class RenameScansToVisits < ActiveRecord::Migration[8.0]
  def change
    rename_table :scans, :visits
    add_column :visits, :source, :string, default: 'link', null: false
    add_index :visits, :source
  end
end
