class CreatePosters < ActiveRecord::Migration[8.0]
  def change
    create_table :posters do |t|
      t.references :user, null: false, foreign_key: true
      t.decimal :latitude, precision: 10, scale: 6
      t.decimal :longitude, precision: 10, scale: 6
      t.text :location_description
      t.string :status, default: 'pending'
      t.text :description

      t.timestamps
    end
  end
end
