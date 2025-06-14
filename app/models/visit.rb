class Visit < ApplicationRecord
  validates :referral_code, presence: true
  validates :ip_address, presence: true
  validates :id, presence: true, uniqueness: true, on: :update
  
  belongs_to :user, foreign_key: :referral_code, primary_key: :referral_code, optional: true
  belongs_to :campaign, optional: true
  
  # Note: qr_id is a text field that matches poster.qr_id, not a foreign key
  def poster
    return nil unless qr_id.present?
    Poster.find_by(qr_id: qr_id)
  end
  
  enum :source, { 
    qr_code: 'qr_code', 
    link: 'link' 
  }
  
  scope :recent, -> { order(created_at: :desc) }
  scope :for_referral_code, ->(code) { where(referral_code: code) }
  scope :geocoded, -> { where.not(geocoded_at: nil) }
  scope :not_geocoded, -> { where(geocoded_at: nil) }
  scope :by_country, ->(code) { where(country_code: code) }
  
  before_create :generate_short_id
  
  def device_info
    return "Unknown device" if user_agent.blank?
    
    agent = user_agent.downcase
    
    # Mobile devices
    if agent.include?('iphone')
      "iPhone"
    elsif agent.include?('ipad')
      "iPad"
    elsif agent.include?('android') && agent.include?('mobile')
      "Android phone"
    elsif agent.include?('android')
      "Android tablet"
    # Desktop browsers
    elsif agent.include?('windows')
      "Windows computer"
    elsif agent.include?('macintosh') || agent.include?('mac os x')
      "Mac computer"
    elsif agent.include?('linux')
      "Linux computer"
    elsif agent.include?('chrome')
      "Chrome browser"
    elsif agent.include?('firefox')
      "Firefox browser"
    elsif agent.include?('safari')
      "Safari browser"
    else
      "Unknown device"
    end
  end
  
  def location_display
    return "Unknown location" unless geocoded_at.present?
    
    parts = []
    parts << city if city.present?
    parts << region if region.present? && region != city
    parts << country_name if country_name.present?
    
    parts.any? ? parts.join(', ') : "Unknown location"
  end
  
  private
  
  def generate_short_id
    return if id.present?
    
    # Generate 12-character base62 string
    chars = ('a'..'z').to_a + ('A'..'Z').to_a + ('0'..'9').to_a
    
    loop do
      self.id = 12.times.map { chars.sample }.join
      break unless Visit.exists?(id: self.id)
    end
  end
  

end
