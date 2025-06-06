class User < ApplicationRecord
  has_many :visits, foreign_key: :referral_code, primary_key: :referral_code, dependent: :destroy
  has_many :posters, dependent: :destroy
  has_many :ticket_transactions, dependent: :destroy
  
  validates :github_id, presence: true, uniqueness: true
  validates :username, presence: true, uniqueness: true
  validates :email, presence: true
  validates :birthday, presence: true, allow_nil: true
  validates :referral_code, presence: true, uniqueness: true
  validate :realistic_birth_year, if: :birthday
  
  before_create :generate_referral_code
  
  def self.from_omniauth(auth)
    user = where(github_id: auth.uid).first_or_initialize do |user|
      user.github_id = auth.uid
      user.username = auth.info.nickname
      user.name = auth.info.name
      user.email = auth.info.email
      user.github_access_token = auth.credentials.token
      user.github_profile = auth.extra.raw_info.to_h
    end
    
    if user.new_record?
      # Ensure referral code is generated before saving with retry logic for uniqueness
      max_attempts = 5
      attempts = 0
      
      begin
        user.send(:generate_referral_code) if user.referral_code.blank?
        user.save!
      rescue ActiveRecord::RecordInvalid => e
        if e.message.include?("Referral code") && attempts < max_attempts
          attempts += 1
          user.referral_code = nil  # Reset to try again
          retry
        else
          raise
        end
      end
    else
      # Update existing user with latest info
      user.update!(
        username: auth.info.nickname,
        name: auth.info.name,
        email: auth.info.email,
        github_access_token: auth.credentials.token,
        github_profile: auth.extra.raw_info.to_h
      )
    end
    
    user
  end
  
  def age
    return nil unless birthday
    
    today = Date.current
    age = today.year - birthday.year
    age -= 1 if today < birthday + age.years
    age
  end
  
  def under_18?
    age && age <= 18
  end
  
  def over_18?
    age && age > 18
  end
  
  def birthday_provided?
    birthday.present?
  end
  
  def eligible_for_program?
    under_18?
  end
  
  def eligible_for_referral_prizes?
    over_18?
  end
  
  def needs_id_verification?
    under_18?
  end
  
  def admin?
    admin
  end
  
  def referral_url
    base_url = ENV['BASE_REFERRAL_URL'] || 'http://localhost:3000'
    "#{base_url}/#{referral_code}"
  end
  
  def ticket_balance
    ticket_transactions.approved.sum(:amount) || 0
  end
  
  private
  
  def realistic_birth_year
    return unless birthday
    
    current_year = Date.current.year
    birth_year = birthday.year
    
    if birth_year >= current_year
      errors.add(:birthday, "Please enter your real date of birth. Birth year cannot be current year or future.")
    elsif birth_year < (current_year - 120)
      errors.add(:birthday, "Please enter a valid birth year.")
    end
  end
  
  def generate_referral_code
    return if referral_code.present?
    
    # Start with current user count and increment until we find an unused code
    next_number = User.count
    max_attempts = 100 # Prevent infinite loops
    attempts = 0
    
    loop do
      candidate_code = self.class.number_to_referral_code(next_number)
      
      # Check if this code is already taken
      unless User.exists?(referral_code: candidate_code)
        self.referral_code = candidate_code
        break
      end
      
      next_number += 1
      attempts += 1
      
      if attempts >= max_attempts
        raise "Unable to generate unique referral code after #{max_attempts} attempts"
      end
    end
  end
  
  def self.number_to_referral_code(num)
    # Base-36 using a-z, 0-9 (lowercase)
    chars = ('a'..'z').to_a + ('0'..'9').to_a
    result = ""
    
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
