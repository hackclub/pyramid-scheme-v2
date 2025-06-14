require 'rails_helper'

# Test the referring domain functionality through HomeController 
# since ApplicationController now handles referring domains directly
RSpec.describe HomeController, type: :controller do
  let(:campaign) { create(:campaign, referring_domain: 'athena.hack.club', redirect_url: 'https://athena.hackclub.com') }
  let(:user) { create(:user, referral_code: 'abc123') }
  
  before do
    allow(Campaign).to receive(:find_by_referring_domain).with('athena.hack.club').and_return(campaign)
    request.host = 'athena.hack.club'
  end

  describe 'referring domain handling via ApplicationController' do
    it 'redirects root path to campaign redirect URL' do
      request.path = '/'
      get :index
      expect(response).to redirect_to('https://athena.hackclub.com')
    end

    it 'redirects single path segment to campaign redirect URL with ref parameter' do
      allow(User).to receive(:find_by).with(referral_code: 'abc123').and_return(user)
      request.path = '/abc123'
      get :index, params: { path_segment: 'abc123' }
      expect(response).to redirect_to("https://athena.hackclub.com?ref=abc123")
    end

    it 'redirects to main site with error for invalid referral code' do
      allow(User).to receive(:find_by).with(referral_code: 'invalid').and_return(nil)
      request.path = '/invalid'
      get :index, params: { path_segment: 'invalid' }
      expect(response).to redirect_to('https://hackclub.win')
    end

    # Note: Visit creation is tested in integration tests due to model complexity
    # it 'creates a visit record for valid referral codes' do
  end
end
