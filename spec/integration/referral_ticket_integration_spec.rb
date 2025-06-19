require 'rails_helper'

RSpec.describe 'Referral Ticket Integration', type: :integration do
  let(:campaign) { create(:campaign, name: 'Test Campaign') }
  let(:referrer) { create(:user) }
  let(:referred_signup) { create(:referred_sign_up, campaign: campaign, referrer: referrer) }
  
  describe 'complete qualification and ticket flow' do
    context 'when a referred signup becomes qualified' do
      it 'creates tickets and updates notification data' do
        # Start with an unqualified signup
        expect(referred_signup.qualified_signup?).to be false
        expect(referred_signup.tickets_issued?).to be false
        expect(TicketTransaction.count).to eq 0
        
        # Simulate qualification detection (this would normally happen in SignupTrackingJob)
        referred_signup.update!(qualified_detected_at: Time.current)
        
        # Call the service directly to issue tickets
        result = ReferralTicketService.issue_tickets_for_qualified_signup(referred_signup)
        
        # Verify ticket creation
        expect(result).to be true
        expect(TicketTransaction.count).to eq 1
        
        ticket = TicketTransaction.last
        expect(ticket.user).to eq(referrer)
        expect(ticket.campaign).to eq(campaign)
        expect(ticket.amount).to eq(3)
        expect(ticket.transaction_type).to eq('sign_up')
        expect(ticket.status).to eq('approved')
        expect(ticket.description).to include(campaign.name)
        
        # Verify signup is marked as tickets issued
        referred_signup.reload
        expect(referred_signup.tickets_issued?).to be true
        
        # Verify referrer's ticket balance increased
        expect(referrer.ticket_balance).to eq(3)
      end
      
      it 'includes ticket information in qualified signup notification' do
        referred_signup.update!(qualified_detected_at: Time.current)
        ReferralTicketService.issue_tickets_for_qualified_signup(referred_signup)
        
        # Test the mailer calculates correct tickets
        mailer_instance = ReferralMailer.new
        total_tickets = mailer_instance.send(:calculate_total_tickets_earned, [referred_signup])
        expect(total_tickets).to eq(3)
        
        # Test the email body includes ticket information
        mail = ReferralMailer.qualified_signup_summary(referrer, [referred_signup])
        body = mail.body.to_s
        expect(body).to include('"total_new_tickets_earned": 3')
        expect(body).to include('"qualified_signups_overview":')
        expect(body).to include('(3 tickets)')
      end
      
      it 'prevents duplicate ticket issuance' do
        # First qualification and ticket issuance
        referred_signup.update!(qualified_detected_at: Time.current)
        ReferralTicketService.issue_tickets_for_qualified_signup(referred_signup)
        
        expect(TicketTransaction.count).to eq(1)
        expect(referrer.ticket_balance).to eq(3)
        
        # Attempt to issue tickets again
        result = ReferralTicketService.issue_tickets_for_qualified_signup(referred_signup)
        
        # Should not create duplicate tickets
        expect(result).to be false
        expect(TicketTransaction.count).to eq(1)
        expect(referrer.ticket_balance).to eq(3)
      end
    end
    
    context 'when signup is not qualified' do
      it 'does not issue tickets' do
        # Signup without qualification
        expect(referred_signup.qualified_signup?).to be false
        
        result = ReferralTicketService.issue_tickets_for_qualified_signup(referred_signup)
        
        expect(result).to be false
        expect(TicketTransaction.count).to eq 0
        expect(referrer.ticket_balance).to eq(0)
      end
    end
  end
end
