require 'rails_helper'

RSpec.describe Visit, type: :model do
  describe 'validations' do
    it 'requires a referral_code' do
      visit = Visit.new(ip_address: '192.168.1.1')
      expect(visit).not_to be_valid
      expect(visit.errors[:referral_code]).to include("can't be blank")
    end

    it 'requires an ip_address' do
      visit = Visit.new(referral_code: 'ABC123')
      expect(visit).not_to be_valid
      expect(visit.errors[:ip_address]).to include("can't be blank")
    end
  end

  describe 'referring_url tracking' do
    it 'can store a referring URL' do
      visit = Visit.new(
        referral_code: 'ABC123',
        ip_address: '192.168.1.1',
        referring_url: 'https://example.com/page'
      )
      expect(visit.referring_url).to eq('https://example.com/page')
    end

    it 'allows nil referring_url' do
      visit = Visit.new(
        referral_code: 'ABC123',
        ip_address: '192.168.1.1',
        referring_url: nil
      )
      expect(visit).to be_valid
    end

    it 'tracks referring_url when creating a visit' do
      visit = Visit.create!(
        referral_code: 'ABC123',
        ip_address: '192.168.1.1',
        user_agent: 'Mozilla/5.0',
        source: 'link',
        referring_url: 'https://social-media.com/post/123'
      )

      expect(visit.referring_url).to eq('https://social-media.com/post/123')
      expect(visit.reload.referring_url).to eq('https://social-media.com/post/123')
    end
  end

  describe 'device_info' do
    it 'returns device information based on user agent' do
      visit = Visit.new(user_agent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X)')
      expect(visit.device_info).to eq('iPhone')
    end
  end

  describe 'location_display' do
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
