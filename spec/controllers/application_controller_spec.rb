require 'rails_helper'

RSpec.describe ApplicationController, type: :controller do
  controller(ApplicationController) do
    def index
      render plain: "success"
    end
  end

  before do
    routes.draw { get 'index' => 'anonymous#index' }
  end

  describe '#handle_referring_domain' do
    context 'when request comes from hackclub.win' do
      before do
        request.host = 'hackclub.win'
        request.path = '/'
      end

      it 'redirects homepage to pyramid.hackclub.com' do
        get :index
        expect(response).to redirect_to('https://pyramid.hackclub.com')
        expect(response.status).to eq(302)
      end
    end

    context 'when request comes from hackclub.win with referral path' do
      before do
        request.host = 'hackclub.win'
        # Create a campaign and user for testing referral paths
        @campaign = create(:campaign, slug: 'athena-award', name: 'Athena Award')
        @user = create(:user, referral_code: 'f')
      end

      it 'does not redirect referral paths like /athena-award/f' do
        # Set request path to simulate referral URL
        allow(request).to receive(:path).and_return('/athena-award/f')
        get :index
        expect(response).not_to be_redirect
        expect(response.body).to eq("success")
      end
    end

    context 'when request comes from pyramid.hackclub.com' do
      before do
        request.host = 'pyramid.hackclub.com'
      end

      it 'does not redirect' do
        get :index
        expect(response).not_to be_redirect
        expect(response.body).to eq("success")
      end
    end
  end
end
