class CreatePosterTemplates < ActiveRecord::Migration[8.0]
  def change
    create_table :poster_templates do |t|
      t.references :campaign, null: false, foreign_key: true
      t.string :name, null: false
      t.text :description
      t.boolean :active, default: true
      t.integer :qr_x, null: false
      t.integer :qr_y, null: false
      t.integer :qr_width, null: false

      t.timestamps
    end
    
    add_index :poster_templates, [:campaign_id, :active]
  end
end
