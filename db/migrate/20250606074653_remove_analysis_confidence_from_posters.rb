class RemoveAnalysisConfidenceFromPosters < ActiveRecord::Migration[8.0]
  def change
    remove_column :posters, :analysis_confidence, :float
  end
end
