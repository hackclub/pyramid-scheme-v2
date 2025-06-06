class CreatePrizes < ActiveRecord::Migration[8.0]
  def change
    create_table :prizes do |t|
      t.string :name, null: false
      t.text :description
      t.integer :cost, null: false
      t.string :emoji, null: false
      t.text :country_restrictions
      t.boolean :active, default: true, null: false
      t.integer :position, null: false

      t.timestamps
    end
    
    add_index :prizes, :active
    add_index :prizes, :position
    add_index :prizes, :cost
  end
end
