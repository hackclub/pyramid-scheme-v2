require 'rails_helper'

RSpec.describe ReferralsController, type: :controller do
  let(:user) { create(:user) }
  let(:campaign) { create(:campaign) }

  describe 'GET #show' do
    context 'with valid referral code and campaign' do
      it 'tracks campaign information in visit' do
        expect(CreateVisitJob).to receive(:perform_later).with(
          user.referral_code,
          request.remote_ip,
          request.user_agent,
          'link',
          nil,
          nil,
          campaign.id
        )

        get :show, params: { 
          referral_code: user.referral_code, 
          campaign_slug: campaign.slug 
        }

        expect(response).to have_http_status(:found)
      end

      it 'tracks QR code scans with campaign information' do
        poster = create(:poster, user: user, campaign: campaign)
        # Set a poster_id for the test
        poster.update!(poster_id: 'test-qr-123')
        
        expect(CreateVisitJob).to receive(:perform_later).with(
          user.referral_code,
          request.remote_ip,
          request.user_agent,
          'qr_code',
          nil,
          'test-qr-123',
          campaign.id
        )

        get :show, params: { 
          referral_code: user.referral_code, 
          campaign_slug: campaign.slug,
          qr: 'test-qr-123'
        }

        expect(response).to have_http_status(:found)
      end
    end

    context 'with invalid campaign slug' do
      it 'redirects to root with alert' do
        get :show, params: { 
          referral_code: user.referral_code, 
          campaign_slug: 'invalid-campaign' 
        }

        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq('Invalid campaign.')
      end
    end

    context 'with invalid referral code' do
      it 'redirects to root with alert' do
        get :show, params: { 
          referral_code: 'invalidcode123', 
          campaign_slug: campaign.slug 
        }

        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq('Invalid referral code.')
      end
    end
  end
end
