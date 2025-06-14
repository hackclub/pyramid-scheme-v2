require 'rails_helper'

RSpec.describe ReferralUrlGenerator, type: :concern do
  let(:user) { create(:user, referral_code: 'abc123') }
  
  # Include the concern in a test class
  let(:test_class) do
    Class.new do
      include ReferralUrlGenerator
      
      def self.base_referral_url
        'https://hackclub.win'
      end
    end
  end
  
  let(:test_instance) { test_class.new }

  describe '#referral_url_for' do
    context 'when campaign has a referring domain' do
      let(:campaign) { create(:campaign, referring_domain: 'athena.hack.club', redirect_url: 'https://athena.hackclub.com') }

      it 'generates URL with referring domain only' do
        url = test_instance.referral_url_for(user, campaign)
        expect(url).to eq('https://athena.hack.club/abc123')
      end
    end

    context 'when campaign has no referring domain' do
      let(:campaign) { create(:campaign, referring_domain: nil, redirect_url: 'https://example.com') }

      it 'generates URL with base URL and campaign slug' do
        url = test_instance.referral_url_for(user, campaign)
        expect(url).to eq("https://hackclub.win/#{campaign.slug}/abc123")
      end
    end
  end

  describe '#campaign_redirect_url_for' do
    let(:campaign) { create(:campaign, redirect_url: 'https://example.com') }

    it 'generates redirect URL with ref parameter' do
      url = test_instance.campaign_redirect_url_for(user, campaign)
      expect(url).to eq('https://example.com?ref=abc123')
    end

    it 'preserves existing query parameters' do
      campaign.redirect_url = 'https://example.com?existing=param'
      url = test_instance.campaign_redirect_url_for(user, campaign)
      expect(url).to eq('https://example.com?existing=param&ref=abc123')
    end
  end
end
