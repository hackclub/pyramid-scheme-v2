require 'rails_helper'

RSpec.describe CreateVisitJob, type: :job do
  let(:user) { create(:user) }
  let(:campaign) { create(:campaign) }
  let(:poster) { create(:poster, user: user, campaign: campaign) }

  describe '#perform' do
    let(:referral_code) { user.referral_code }
    let(:ip_address) { '203.0.113.1' } # Public IP for testing
    let(:user_agent) { 'Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X)' }

    context 'when campaign_id is provided' do
      it 'creates a visit with campaign association' do
        expect {
          CreateVisitJob.perform_now(
            referral_code,
            ip_address,
            user_agent,
            'link',
            'https://example.com',
            nil,
            campaign.id
          )
        }.to change(Visit, :count).by(1)

        visit = Visit.last
        expect(visit.campaign).to eq(campaign)
        expect(visit.referral_code).to eq(referral_code)
        expect(visit.source).to eq('link')
      end
    end

    context 'when qr_id is provided' do
      it 'creates a visit with both campaign and poster associations' do
        # Set a specific qr_id for this test
        poster.update!(qr_id: 'test123')
        
        expect {
          CreateVisitJob.perform_now(
            referral_code,
            ip_address,
            user_agent,
            'qr_code',
            nil,
            'test123',  # Using the qr_id instead of the internal ID
            campaign.id
          )
        }.to change(Visit, :count).by(1)

        visit = Visit.last
        expect(visit.campaign).to eq(campaign)
        expect(visit.qr_id).to eq('test123')
        expect(visit.poster).to eq(poster)  # Should still find poster via qr_id association
        expect(visit.source).to eq('qr_code')
      end
    end

    context 'when no campaign_id is provided' do
      it 'creates a visit without campaign association' do
        expect {
          CreateVisitJob.perform_now(
            referral_code,
            ip_address,
            user_agent,
            'link'
          )
        }.to change(Visit, :count).by(1)

        visit = Visit.last
        expect(visit.campaign).to be_nil
        expect(visit.referral_code).to eq(referral_code)
      end
    end

    context 'with duplicate visits' do
      it 'prevents duplicate visits from same IP within 1 second' do
        # Create first visit
        CreateVisitJob.perform_now(referral_code, ip_address, user_agent, 'link', nil, nil, campaign.id)
        
        expect {
          # Try to create another visit immediately
          CreateVisitJob.perform_now(referral_code, ip_address, user_agent, 'link', nil, nil, campaign.id)
        }.not_to change(Visit, :count)
      end
    end

    context 'with private IP addresses' do
      let(:private_ip) { '192.168.1.1' }

      it 'creates visit with geocoded_at set but no location data' do
        CreateVisitJob.perform_now(referral_code, private_ip, user_agent, 'link', nil, nil, campaign.id)
        
        visit = Visit.last
        expect(visit.geocoded_at).to be_present
        expect(visit.city).to be_nil
        expect(visit.country_name).to be_nil
      end
    end
  end
end
