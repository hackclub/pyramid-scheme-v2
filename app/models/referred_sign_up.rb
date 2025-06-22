class ReferredSignUp < ApplicationRecord
  belongs_to :campaign
  belongs_to :referrer, class_name: "User"
  
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :campaign_id, presence: true
  validates :referrer_id, presence: true
  
  # IMPORTANT: Never display the raw email in UI. Always use email_for_display instead!
  
  # Scopes for different states
  scope :with_new_signups, -> { where.not(signup_detected_at: nil).where(qualified_detected_at: nil) }
  scope :with_qualified_signups, -> { where.not(qualified_detected_at: nil) }
  scope :unnotified_new_signups, -> { where(new_signup_notified_at: nil).where.not(signup_detected_at: nil).where(qualified_detected_at: nil) }
  scope :unnotified_qualified_signups, -> { where(qualified_signup_notified_at: nil).where.not(qualified_detected_at: nil) }
  
  # Check if this is a new signup (has signup_detected_at but no qualification yet)
  def new_signup?
    signup_detected_at.present? && qualified_detected_at.nil?
  end
  
  # Check if this is a qualified signup
  def qualified_signup?
    qualified_detected_at.present?
  end
  
  # Check if we've notified about new signup
  def new_signup_notified?
    new_signup_notified_at.present?
  end
  
  # Check if we've notified about qualification
  def qualified_signup_notified?
    qualified_signup_notified_at.present?
  end
  
  # Check if tickets have been issued for this signup
  def tickets_issued?
    tickets_issued_at.present?
  end
  
  # Mark as notified for new signup
  def mark_new_signup_notified!
    update!(new_signup_notified_at: Time.current)
  end
  
  # Mark as notified for qualification
  def mark_qualified_signup_notified!
    update!(qualified_signup_notified_at: Time.current)
  end
  
  # Mark tickets as issued
  def mark_tickets_issued!
    update!(tickets_issued_at: Time.current)
  end
  
  # Get a specific field value from loops_data
  def loops_field_value(field_name)
    return nil unless loops_data.is_a?(Hash)
    loops_data[field_name.to_s]
  end
  
  # Set a specific field value in loops_data
  def set_loops_field_value(field_name, value)
    self.loops_data ||= {}
    self.loops_data[field_name.to_s] = value
  end
  
  # Get qualification progress for this campaign
  def qualification_progress
    # Try to get specific progress data from warehouse
    if campaign&.qualification_progress_field.present?
      progress_data = loops_field_value(campaign.qualification_progress_field)
      return progress_data if progress_data.present?
    end
    
    # Fall back to campaign's default text
    campaign&.default_qualification_text
  end
  
  # Get redacted email for display purposes - ALWAYS use this method when showing emails in UI
  def email_for_display
    return email if email.blank?
    
    local_part, domain = email.split('@', 2)
    return email if domain.blank? || local_part.blank?
    
    # Redact local part: show first 3 characters + asterisks for remaining characters
    redacted_local = if local_part.length <= 3
                       local_part + '*'
                     else
                       local_part[0, 3] + '*' * (local_part.length - 3)
                     end
    
    # Common domains to show in full
    common_domains = %w[
      gmail.com outlook.com hotmail.com yahoo.com icloud.com
      protonmail.com aol.com live.com msn.com
    ]
    
    if common_domains.include?(domain.downcase)
      # Show full domain for common providers
      redacted_domain = domain
    else
      # Redact custom domains: show first 3 chars + asterisks + TLD
      domain_parts = domain.split('.')
      if domain_parts.length >= 2
        main_domain = domain_parts[0..-2].join('.')
        tld = domain_parts.last
        
        redacted_main = if main_domain.length <= 3
                          main_domain + '*' * [1, 6 - main_domain.length].max
                        else
                          main_domain[0, 3] + '*' * [1, main_domain.length - 3].max
                        end
        
        redacted_domain = "#{redacted_main}.#{tld}"
      else
        # Fallback for edge cases
        redacted_domain = domain[0, 3] + '*' * [1, domain.length - 3].max
      end
    end
    
    "#{redacted_local}@#{redacted_domain}"
  end
end
