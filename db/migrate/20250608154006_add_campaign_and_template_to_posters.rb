class AddCampaignAndTemplateToPosters < ActiveRecord::Migration[8.0]
  def change
    add_reference :posters, :campaign, null: true, foreign_key: true
    add_reference :posters, :poster_template, null: true, foreign_key: true
  end
end
