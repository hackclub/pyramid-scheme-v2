require 'rails_helper'

RSpec.describe ReferralTicketService do
  let(:campaign) { create(:campaign, name: 'Test Campaign') }
  let(:referrer) { create(:user) }
  let(:referred_signup) { create(:referred_sign_up, campaign: campaign, referrer: referrer) }
  
  describe '.issue_tickets_for_qualified_signup' do
    it 'creates service instance and calls issue_tickets' do
      service_instance = instance_double(described_class)
      allow(described_class).to receive(:new).with(referred_signup).and_return(service_instance)
      allow(service_instance).to receive(:issue_tickets).and_return(true)
      
      result = described_class.issue_tickets_for_qualified_signup(referred_signup)
      
      expect(described_class).to have_received(:new).with(referred_signup)
      expect(service_instance).to have_received(:issue_tickets)
      expect(result).to be true
    end
  end
  
  describe '#issue_tickets' do
    let(:service) { described_class.new(referred_signup) }
    
    context 'when signup is qualified and tickets not yet issued' do
      before do
        referred_signup.update!(qualified_detected_at: Time.current)
      end
      
      it 'creates a ticket transaction' do
        expect { service.issue_tickets }.to change(TicketTransaction, :count).by(1)
        
        transaction = TicketTransaction.last
        expect(transaction.user).to eq(referrer)
        expect(transaction.campaign).to eq(campaign)
        expect(transaction.amount).to eq(3)
        expect(transaction.transaction_type).to eq('sign_up')
        expect(transaction.status).to eq('approved')
        expect(transaction.description).to include(referred_signup.email_for_display)
        expect(transaction.description).to include(campaign.name)
      end
      
      it 'marks tickets as issued' do
        expect { service.issue_tickets }.to change { referred_signup.reload.tickets_issued? }.from(false).to(true)
      end
      
      it 'returns true' do
        expect(service.issue_tickets).to be true
      end
      
      it 'logs success message' do
        allow(Rails.logger).to receive(:info)
        
        service.issue_tickets
        
        expect(Rails.logger).to have_received(:info).with(
          a_string_matching(/Issued 3 tickets for qualified signup.*Test Campaign/)
        )
      end
    end
    
    context 'when signup is not qualified' do
      it 'does not create ticket transaction' do
        expect { service.issue_tickets }.not_to change(TicketTransaction, :count)
      end
      
      it 'does not mark tickets as issued' do
        expect { service.issue_tickets }.not_to change { referred_signup.reload.tickets_issued? }
      end
      
      it 'returns false' do
        expect(service.issue_tickets).to be false
      end
    end
    
    context 'when tickets already issued' do
      before do
        referred_signup.update!(
          qualified_detected_at: Time.current,
          tickets_issued_at: Time.current
        )
      end
      
      it 'does not create ticket transaction' do
        expect { service.issue_tickets }.not_to change(TicketTransaction, :count)
      end
      
      it 'returns false' do
        expect(service.issue_tickets).to be false
      end
    end
    
    context 'when ticket creation fails' do
      before do
        referred_signup.update!(qualified_detected_at: Time.current)
        allow(TicketTransaction).to receive(:create!).and_raise(StandardError.new('Database error'))
        allow(Rails.logger).to receive(:error)
      end
      
      it 'does not mark tickets as issued' do
        expect { service.issue_tickets }.not_to change { referred_signup.reload.tickets_issued? }
      end
      
      it 'returns false' do
        expect(service.issue_tickets).to be false
      end
      
      it 'logs error message' do
        service.issue_tickets
        
        expect(Rails.logger).to have_received(:error).with(
          a_string_matching(/Failed to issue tickets for referred signup.*Database error/)
        )
      end
    end
  end
end
