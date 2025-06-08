require 'rails_helper'

RSpec.describe Admin::CampaignsController, type: :controller do
  let(:admin_user) { create(:user, admin: true) }
  let(:regular_user) { create(:user, admin: false) }

  before do
    # Mock the admin_user? method
    allow(controller).to receive(:admin_user?).and_return(false)
    allow(controller).to receive(:current_user).and_return(regular_user)
  end

  describe 'access control' do
    it 'redirects non-admin users' do
      get :index
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq('Access denied. Admin privileges required.')
    end

    context 'when user is admin' do
      before do
        allow(controller).to receive(:admin_user?).and_return(true)
        allow(controller).to receive(:current_user).and_return(admin_user)
      end

      it 'allows admin access to index' do
        get :index
        expect(response).to have_http_status(:success)
      end
    end
  end

  describe 'as admin user' do
    before do
      allow(controller).to receive(:admin_user?).and_return(true)
      allow(controller).to receive(:current_user).and_return(admin_user)
    end

    describe 'GET #index' do
      it 'displays all campaigns' do
        campaign1 = create(:campaign, name: 'First Campaign')
        campaign2 = create(:campaign, name: 'Second Campaign')

        get :index

        expect(response).to have_http_status(:success)
      end
    end

    describe 'GET #new' do
      it 'shows new campaign form' do
        get :new

        expect(response).to have_http_status(:success)
      end
    end

    describe 'POST #create' do
      context 'with valid parameters' do
        let(:valid_params) do
          {
            campaign: {
              name: 'Test Campaign',
              redirect_url: 'https://example.com',
              share_text: 'Join this awesome campaign!',
              active: true
            }
          }
        end

        it 'creates a new campaign' do
          expect {
            post :create, params: valid_params
          }.to change(Campaign, :count).by(1)

          campaign = Campaign.last
          expect(campaign.name).to eq('Test Campaign')
          expect(campaign.redirect_url).to eq('https://example.com')
          expect(campaign.share_text).to eq('Join this awesome campaign!')
          expect(campaign.active).to be true
        end

        it 'redirects to campaigns index with success notice' do
          post :create, params: valid_params

          expect(response).to redirect_to(admin_campaigns_path)
          expect(flash[:notice]).to eq('Campaign created successfully!')
        end

        it 'generates slug from name when not provided' do
          post :create, params: valid_params

          campaign = Campaign.last
          expect(campaign.slug).to eq('test-campaign')
        end
      end

      context 'with invalid parameters' do
        let(:invalid_params) do
          {
            campaign: {
              name: '',  # Required field
              redirect_url: 'invalid-url'  # Invalid format
            }
          }
        end

        it 'does not create a campaign' do
          expect {
            post :create, params: invalid_params
          }.not_to change(Campaign, :count)
        end

        it 'returns unprocessable entity status' do
          post :create, params: invalid_params

          expect(response).to have_http_status(:unprocessable_entity)
        end


      end

      context 'does not permit description or emoji' do
        let(:params_with_extra_fields) do
          {
            campaign: {
              name: 'Test Campaign',
              redirect_url: 'https://example.com',
              description: 'This should not be saved',
              emoji: '🎯'
            }
          }
        end

        it 'ignores description and emoji parameters' do
          post :create, params: params_with_extra_fields

          campaign = Campaign.last
          expect(campaign.name).to eq('Test Campaign')
          # These fields should not exist in the database anymore
          expect { campaign.description }.to raise_error(NoMethodError)
          expect { campaign.emoji }.to raise_error(NoMethodError)
        end
      end
    end

    describe 'GET #edit' do
      let(:campaign) { create(:campaign) }

      it 'shows edit campaign form' do
        get :edit, params: { id: campaign.slug }

        expect(response).to have_http_status(:success)
      end
    end

    describe 'PATCH #update' do
      let(:campaign) { create(:campaign, name: 'Original Name') }

      context 'with valid parameters' do
        let(:update_params) do
          {
            id: campaign.slug,
            campaign: {
              name: 'Updated Name',
              share_text: 'Updated share text'
            }
          }
        end

        it 'updates the campaign' do
          patch :update, params: update_params

          campaign.reload
          expect(campaign.name).to eq('Updated Name')
          expect(campaign.share_text).to eq('Updated share text')
        end

        it 'redirects to campaigns index with success notice' do
          patch :update, params: update_params

          expect(response).to redirect_to(admin_campaigns_path)
          expect(flash[:notice]).to eq('Campaign updated successfully!')
        end
      end

      context 'with invalid parameters' do
        let(:invalid_update_params) do
          {
            id: campaign.slug,
            campaign: {
              name: '',  # Required field
              redirect_url: 'invalid-url'
            }
          }
        end

        it 'does not update the campaign' do
          original_name = campaign.name
          patch :update, params: invalid_update_params

          campaign.reload
          expect(campaign.name).to eq(original_name)
        end

        it 'returns unprocessable entity status' do
          patch :update, params: invalid_update_params

          expect(response).to have_http_status(:unprocessable_entity)
        end
      end
    end

    describe 'PATCH #toggle' do
      let(:campaign) { create(:campaign, active: true) }

      it 'toggles campaign active status' do
        patch :toggle, params: { id: campaign.slug }

        campaign.reload
        expect(campaign.active).to be false
      end

      it 'redirects with appropriate notice' do
        patch :toggle, params: { id: campaign.slug }

        expect(response).to redirect_to(admin_campaigns_path)
        expect(flash[:notice]).to eq('Campaign deactivated successfully!')
      end

      it 'shows activated notice when turning on' do
        campaign.update!(active: false)

        patch :toggle, params: { id: campaign.slug }

        expect(flash[:notice]).to eq('Campaign activated successfully!')
      end
    end

    describe 'DELETE #destroy' do
      let!(:campaign) { create(:campaign) }

      it 'deletes the campaign' do
        expect {
          delete :destroy, params: { id: campaign.slug }
        }.to change(Campaign, :count).by(-1)
      end

      it 'redirects to campaigns index with success notice' do
        delete :destroy, params: { id: campaign.slug }

        expect(response).to redirect_to(admin_campaigns_path)
        expect(flash[:notice]).to eq('Campaign deleted successfully!')
      end
    end
  end
end
