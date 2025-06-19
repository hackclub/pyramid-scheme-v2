class AddTicketsIssuedAtToReferredSignUps < ActiveRecord::Migration[8.0]
  def change
    add_column :referred_sign_ups, :tickets_issued_at, :timestamp
  end
end
