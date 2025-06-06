class AddAddressFieldsToPosters < ActiveRecord::Migration[8.0]
  def change
    add_column :posters, :address, :string
    add_column :posters, :city, :string
    add_column :posters, :state, :string
    add_column :posters, :country, :string
  end
end
