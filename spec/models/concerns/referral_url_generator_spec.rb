require 'rails_helper'

RSpec.describe ReferralUrlGenerator, type: :model do
  # Create a test class that includes the concern
  let(:test_class) do
    Class.new do
      include ReferralUrlGenerator
      
      def self.name
        'TestClass'
      end
    end
  end
  
  let(:test_instance) { test_class.new }
  let(:user) { create(:user) }
  let(:campaign) { create(:campaign) }

  describe '.base_referral_url' do
    it 'returns ENV BASE_REFERRAL_URL when set' do
      allow(ENV).to receive(:[]).with('BASE_REFERRAL_URL').and_return('https://custom.domain.com')
      expect(test_class.base_referral_url).to eq('https://custom.domain.com')
    end

    it 'falls back to Rails default_url_options host' do
      allow(ENV).to receive(:[]).with('BASE_REFERRAL_URL').and_return(nil)
      allow(Rails.application.routes.default_url_options).to receive(:[]).with(:host).and_return('rails-default.com')
      expect(test_class.base_referral_url).to eq('rails-default.com')
    end

    it 'falls back to localhost:3000 when nothing else is set' do
      allow(ENV).to receive(:[]).with('BASE_REFERRAL_URL').and_return(nil)
      allow(Rails.application.routes.default_url_options).to receive(:[]).with(:host).and_return(nil)
      expect(test_class.base_referral_url).to eq('http://localhost:3000')
    end
  end

  describe '#referral_url_for' do
    context 'when campaign has no referring domain' do
      before do
        campaign.update!(referring_domain: nil)
      end

      it 'generates URL using base_referral_url' do
        allow(test_class).to receive(:base_referral_url).and_return('https://hackclub.win')
        url = test_instance.referral_url_for(user, campaign)
        expected_url = "https://hackclub.win/#{campaign.slug}/#{user.referral_code}"
        expect(url).to eq(expected_url)
      end
    end

    context 'when campaign has referring domain' do
      before do
        campaign.update!(referring_domain: 'signup.athena.hackclub.com')
      end

      it 'generates URL using referring domain' do
        url = test_instance.referral_url_for(user, campaign)
        expected_url = "https://signup.athena.hackclub.com/#{campaign.slug}/#{user.referral_code}"
        expect(url).to eq(expected_url)
      end

      it 'uses https protocol for referring domain' do
        campaign.update!(referring_domain: 'custom.domain.example')
        url = test_instance.referral_url_for(user, campaign)
        expect(url).to start_with('https://custom.domain.example/')
      end
    end

    context 'when campaign has empty referring domain' do
      before do
        campaign.update!(referring_domain: '')
      end

      it 'generates URL using base_referral_url' do
        allow(test_class).to receive(:base_referral_url).and_return('https://hackclub.win')
        url = test_instance.referral_url_for(user, campaign)
        expected_url = "https://hackclub.win/#{campaign.slug}/#{user.referral_code}"
        expect(url).to eq(expected_url)
      end
    end

    it 'raises error when campaign is nil' do
      expect {
        test_instance.referral_url_for(user, nil)
      }.to raise_error(ArgumentError, "A campaign must be provided to generate a referral URL.")
    end
  end

  describe '#campaign_redirect_url_for' do
    it 'generates redirect URL with ref parameter' do
      url = test_instance.campaign_redirect_url_for(user, campaign)
      expected_url = "#{campaign.redirect_url}?ref=#{user.referral_code}"
      expect(url).to eq(expected_url)
    end

    it 'handles existing query parameters' do
      campaign.update!(redirect_url: 'https://example.com/path?existing=param')
      url = test_instance.campaign_redirect_url_for(user, campaign)
      expect(url).to include("existing=param")
      expect(url).to include("ref=#{user.referral_code}")
    end

    it 'returns nil when campaign is nil' do
      url = test_instance.campaign_redirect_url_for(user, nil)
      expect(url).to be_nil
    end

    it 'returns nil when campaign redirect_url is nil' do
      allow(campaign).to receive(:redirect_url).and_return(nil)
      url = test_instance.campaign_redirect_url_for(user, campaign)
      expect(url).to be_nil
    end
  end
end
