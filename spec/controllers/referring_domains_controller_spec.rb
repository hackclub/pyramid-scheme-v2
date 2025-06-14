require 'rails_helper'

RSpec.describe ReferringDomainsController, type: :controller do
  let(:campaign) { create(:campaign, referring_domain: 'athena.hack.club', redirect_url: 'https://athena.hackclub.com') }
  let(:user) { create(:user, referral_code: 'abc123') }
  
  before do
    allow(Campaign).to receive(:find_by_referring_domain).with('athena.hack.club').and_return(campaign)
    request.host = 'athena.hack.club'
  end

  describe 'GET #index' do
    it 'redirects to campaign redirect URL' do
      get :index
      expect(response).to redirect_to('https://athena.hackclub.com')
    end

    it 'redirects to main site URL if no campaign found' do
      allow(Campaign).to receive(:find_by_referring_domain).with('athena.hack.club').and_return(nil)
      
      get :index
      expect(response).to redirect_to('https://hackclub.win')
    end
  end

  describe 'GET #show' do
    it 'redirects to campaign redirect URL with referral code' do
      get :show, params: { referral_code: user.referral_code }
      expect(response).to redirect_to("https://athena.hackclub.com?ref=#{user.referral_code}")
    end

    it 'redirects to main site with error for invalid referral code' do
      get :show, params: { referral_code: 'invalid' }
      expect(response).to redirect_to('https://hackclub.win')
      expect(flash[:alert]).to eq('Invalid referral code.')
    end

    # Note: Visit creation tested in integration tests
    # it 'creates a visit record' do
  end
end
