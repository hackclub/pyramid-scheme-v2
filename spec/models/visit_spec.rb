require 'rails_helper'

RSpec.describe Visit, type: :model do
  let(:user) { create(:user) }
  let(:campaign) { create(:campaign) }
  let(:poster) { create(:poster, user: user, campaign: campaign) }

  describe 'associations' do
    it { should belong_to(:user).optional }
    it { should belong_to(:campaign).optional }
    
    it 'finds poster by qr_id text matching' do
      visit = Visit.new(qr_id: poster.qr_id)
      expect(visit.poster).to eq(poster)
    end
    
    it 'returns nil when no poster has matching qr_id' do
      visit = Visit.new(qr_id: 'nonexistent')
      expect(visit.poster).to be_nil
    end
  end

  describe 'validations' do
    it { should validate_presence_of(:referral_code) }
    it { should validate_presence_of(:ip_address) }
  end

  describe 'campaign tracking' do
    it 'saves campaign information when visit is created' do
      visit = Visit.create!(
        referral_code: user.referral_code,
        ip_address: '192.168.1.1',
        source: 'link',
        campaign: campaign
      )

      expect(visit.campaign).to eq(campaign)
      expect(visit.campaign_id).to eq(campaign.id)
    end

    it 'associates visits with campaigns for analytics' do
      visit1 = Visit.create!(
        referral_code: user.referral_code,
        ip_address: '192.168.1.1',
        source: 'link',
        campaign: campaign
      )

      visit2 = Visit.create!(
        referral_code: user.referral_code,
        ip_address: '192.168.1.2',
        source: 'qr_code',
        campaign: campaign
      )

      expect(campaign.visits).to include(visit1, visit2)
    end

    it 'can track visits without campaigns for backward compatibility' do
      visit = Visit.create!(
        referral_code: user.referral_code,
        ip_address: '192.168.1.1',
        source: 'link'
      )

      expect(visit.campaign).to be_nil
      expect(visit).to be_valid
    end
  end

  describe '#device_info' do
    it 'returns device information from user agent' do
      visit = Visit.new(user_agent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X)')
      expect(visit.device_info).to eq('iPhone')
    end

    it 'returns unknown device for blank user agent' do
      visit = Visit.new(user_agent: '')
      expect(visit.device_info).to eq('Unknown device')
    end
  end

  describe '#location_display' do
    it 'returns formatted location when geocoded' do
      visit = Visit.new(
        city: 'San Francisco',
        region: 'California',
        country_name: 'United States',
        geocoded_at: Time.current
      )
      
      expect(visit.location_display).to eq('San Francisco, California, United States')
    end

    it 'returns unknown location when not geocoded' do
      visit = Visit.new
      expect(visit.location_display).to eq('Unknown location')
    end
  end
end
