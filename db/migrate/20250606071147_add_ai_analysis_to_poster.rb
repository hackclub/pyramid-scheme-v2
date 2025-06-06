class AddAiAnalysisToPoster < ActiveRecord::Migration[8.0]
  def change
    add_column :posters, :indoor_outdoor, :string
    add_column :posters, :poster_detected, :boolean
    add_column :posters, :analysis_confidence, :float
    add_column :posters, :analyzed_at, :datetime
  end
end
