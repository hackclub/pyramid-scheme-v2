require 'rails_helper'

RSpec.describe ReferringDomainsController, type: :controller do
  let(:user) { create(:user) }
  let(:campaign) { create(:campaign, referring_domain: 'signup.athena.hackclub.com') }

  before do
    # Mock the host to match the campaign's referring domain
    allow(request).to receive(:host).and_return('signup.athena.hackclub.com')
  end

  describe 'GET #index' do
    context 'when visiting root path on referring domain' do
      it 'renders the referring domain index page' do
        get :index
        expect(response).to have_http_status(:success)
        expect(response).to render_template(:index)
      end

      it 'assigns the detected campaign' do
        get :index
        expect(assigns(:campaign)).to eq(campaign)
      end
    end

    context 'when visiting unknown referring domain' do
      before do
        allow(request).to receive(:host).and_return('unknown.domain.com')
      end

      it 'redirects to main site' do
        get :index
        expect(response).to redirect_to('https://hackclub.win')
      end
    end
  end

  describe 'GET #show' do
    let(:referral_code) { user.referral_code }

    context 'when visiting referral URL on referring domain' do
      it 'redirects to campaign URL with ref parameter' do
        get :show, params: { referral_code: referral_code }
        expected_redirect = "#{campaign.redirect_url}?ref=#{referral_code}"
        expect(response).to redirect_to(expected_redirect)
      end

      it 'creates a visit record' do
        expect {
          get :show, params: { referral_code: referral_code }
        }.to change(Visit, :count).by(1)
      end

      it 'sets the correct visit attributes' do
        get :show, params: { referral_code: referral_code }
        visit = Visit.last
        expect(visit.user).to eq(user)
        expect(visit.campaign).to eq(campaign)
        expect(visit.source).to eq('link')
      end
    end

    context 'with QR parameter' do
      it 'creates visit with qr_code source' do
        get :show, params: { referral_code: referral_code, qr: 'abc123' }
        visit = Visit.last
        expect(visit.source).to eq('qr_code')
        expect(visit.qr_id).to eq('abc123')
      end
    end

    context 'with invalid referral code' do
      it 'redirects to main site with error' do
        get :show, params: { referral_code: 'invalid-code' }
        expect(response).to redirect_to('https://hackclub.win')
        expect(flash[:alert]).to eq('Invalid referral code.')
      end
    end

    context 'when visiting from unknown referring domain' do
      before do
        allow(request).to receive(:host).and_return('unknown.domain.com')
      end

      it 'redirects to main site' do
        get :show, params: { referral_code: referral_code }
        expect(response).to redirect_to('https://hackclub.win')
      end
    end
  end
end
