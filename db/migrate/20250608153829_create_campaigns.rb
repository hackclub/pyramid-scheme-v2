class CreateCampaigns < ActiveRecord::Migration[8.0]
  def change
    create_table :campaigns do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.text :description
      t.string :redirect_url, null: false
      t.boolean :active, default: true
      t.date :start_date
      t.date :end_date

      t.timestamps
    end
    
    add_index :campaigns, :slug, unique: true
    add_index :campaigns, :active
  end
end
