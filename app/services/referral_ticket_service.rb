class ReferralTicketService
  DEFAULT_SIGNUP_TICKETS = 3
  
  def self.issue_tickets_for_qualified_signup(referred_signup)
    new(referred_signup).issue_tickets
  end
  
  def initialize(referred_signup)
    @referred_signup = referred_signup
  end
  
  def issue_tickets
    return false unless should_issue_tickets?
    
    begin
      create_ticket_transaction
      mark_tickets_issued
      Rails.logger.info "Issued #{ticket_amount} tickets for qualified signup: #{@referred_signup.email} (Campaign: #{@referred_signup.campaign.name})"
      true
    rescue => e
      Rails.logger.error "Failed to issue tickets for referred signup #{@referred_signup.id}: #{e.message}"
      false
    end
  end
  
  private
  
  def should_issue_tickets?
    return false unless @referred_signup.qualified_signup?
    return false if @referred_signup.tickets_issued?
    
    true
  end
  
  def create_ticket_transaction
    TicketTransaction.create!(
      user: @referred_signup.referrer,
      campaign: @referred_signup.campaign,
      amount: ticket_amount,
      description: ticket_description,
      transaction_type: 'sign_up',
      status: 'approved'
    )
  end
  
  def mark_tickets_issued
    @referred_signup.mark_tickets_issued!
  end
  
  def ticket_amount
    # For now, use default amount. Could be made configurable per campaign in the future
    DEFAULT_SIGNUP_TICKETS
  end
  
  def ticket_description
    "Referral signup qualified: #{@referred_signup.email_for_display} (Campaign: #{@referred_signup.campaign.name})"
  end
end
