class CreateReferredSignUps < ActiveRecord::Migration[8.0]
  def change
    create_table :referred_sign_ups do |t|
      t.string :email
      t.string :campaign_id, null: false, limit: 8
      t.foreign_key :campaigns, column: :campaign_id
      t.string :referrer_id, null: false, limit: 8
      t.foreign_key :users, column: :referrer_id
      t.jsonb :loops_data
      t.datetime :signup_detected_at
      t.datetime :qualified_detected_at
      t.datetime :new_signup_notified_at
      t.datetime :qualified_signup_notified_at

      t.timestamps
    end
  end
end
