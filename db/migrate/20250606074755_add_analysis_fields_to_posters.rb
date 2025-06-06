class AddAnalysisFieldsToPosters < ActiveRecord::Migration[8.0]
  def change
    add_column :posters, :properly_adhered, :boolean
    add_column :posters, :recommendation, :string
    add_column :posters, :reasoning, :text
  end
end
