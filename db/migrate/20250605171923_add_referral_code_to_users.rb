class AddReferralCodeToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :referral_code, :string
    add_index :users, :referral_code, unique: true
    
    # Generate referral codes for existing users
    reversible do |dir|
      dir.up do
        User.reset_column_information
        User.find_each.with_index do |user, index|
          user.update_column(:referral_code, generate_referral_code(index))
        end
        
        # Now make the column not null
        change_column_null :users, :referral_code, false
      end
    end
  end
  
  private
  
  def generate_referral_code(index)
    # Base-36 using a-z, 0-9 (lowercase)
    chars = ('a'..'z').to_a + ('0'..'9').to_a
    result = ""
    num = index
    
    if num == 0
      return 'a'
    end
    
    while num > 0
      result = chars[num % 36] + result
      num = num / 36
    end
    
    result
  end
end
