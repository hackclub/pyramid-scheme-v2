class User < ApplicationRecord
  include ReferralUrlGenerator
  
  has_many :visits, foreign_key: :referral_code, primary_key: :referral_code, dependent: :destroy
  has_many :posters, dependent: :destroy
  has_many :ticket_transactions, dependent: :destroy
  has_many :referred_sign_ups, foreign_key: :referrer_id, dependent: :destroy
  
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
      # Ensure referral code is generated
      user.send(:generate_referral_code) if user.referral_code.blank?
      user.save!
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
  
  def referral_url(campaign)
    referral_url_for(self, campaign)
  end
  
  def campaign_referral_url(campaign_slug)
    campaign = Campaign.find_by!(slug: campaign_slug)
    referral_url_for(self, campaign)
  end

  def next_qr_ids(count)
    # Start from where we left off, or start from 'a' if this is the first time
    if last_generated_qr_id.present?
      current_id = last_generated_qr_id
    else
      current_id = nil # Will start with 'a' on first iteration
    end
    
    ids = []
    count.times do
      if current_id.nil?
        current_id = 'a'
      else
        current_id = next_sequential_id(current_id)
      end
      ids << current_id
    end
    
    # Update the last generated ID
    update!(last_generated_qr_id: ids.last)
    
    ids
  end
  
  def ticket_balance(campaign = nil)
    scope = ticket_transactions.approved
    scope = scope.where(campaign: campaign) if campaign
    scope.sum(:amount) || 0
  end
  
  def campaign_ticket_balance(campaign)
    ticket_balance(campaign)
  end
  
  def campaigns_with_activity
    Campaign.joins(:ticket_transactions)
           .where(ticket_transactions: { user: self, status: 'approved' })
           .distinct
  end
  
  private

  def next_sequential_id(current_id)
    # Handle single character progression: a-z, 0-9
    if current_id.length == 1
      if current_id == 'z'
        return '0'
      elsif current_id == '9'
        return 'aa'
      elsif current_id.match?(/[a-y]/)
        return (current_id.ord + 1).chr
      else # current_id.match?(/[0-8]/)
        return (current_id.ord + 1).chr
      end
    end
    
    # Handle multi-character progression
    chars = current_id.chars
    carry = true
    (chars.length - 1).downto(0) do |i|
      if carry
        chars[i] = next_char(chars[i])
        carry = (chars[i] == 'a') # We wrapped around
      end
    end
    
    if carry
      # We need to add a new character at the beginning
      'a' + chars.join
    else
      chars.join
    end
  end

  def next_char(char)
    if char == 'z'
      'a'
    elsif char.match?(/[a-y]/)
      (char.ord + 1).chr
    elsif char == '9'
      'a'
    else # char.match?(/[0-8]/)
      (char.ord + 1).chr
    end
  end

  def next_id_from_number(num)
    # Base-36 using a-z, 0-9 (lowercase)
    chars = ('a'..'z').to_a + ('0'..'9').to_a
    
    if num < 0
      return 'a'
    end
    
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
